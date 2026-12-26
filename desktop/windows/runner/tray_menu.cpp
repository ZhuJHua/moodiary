#include "tray_menu.h"

#include <dwmapi.h>
#include <shellscalingapi.h>
#include <windowsx.h>

#include <algorithm>
#include <any>
#include <charconv>
#include <cmath>
#include <string_view>
#include <utility>

#include "win32_window.h"

namespace {

constexpr wchar_t kTrayMenuClassName[] = L"CN_YOOSS_MOODIARY_TRAY_MENU";
constexpr DWORD kDwmwaWindowCornerPreference = 33;
constexpr DWORD kDwmwaBorderColor = 34;
constexpr DWORD kDwmwcpRound = 2;

// Matches mui/menu_panel.dart pointer-density metrics in DIPs.
constexpr float kOuterInset = 4.0f;
constexpr float kMinWidth = 184.0f, kMaxWidth = 320.0f;
constexpr float kRowHeight = 30.0f, kRowSpacing = 3.0f;
constexpr float kRowPaddingX = 12.0f, kRowRadius = 8.0f;
constexpr float kIconBox = 16.0f, kIconGap = 10.0f;
constexpr float kIconStroke = 1.75f, kIconScale = kIconBox / 24.0f;
constexpr float kFontSize = 13.0f;
constexpr float kDividerInsetX = 8.0f, kDividerMarginY = 4.0f;
constexpr float kDividerThickness = 1.0f;
constexpr float kDividerHeight = kDividerMarginY * 2.0f + kDividerThickness;
constexpr float kLabelMeasurePad = 4.0f, kScreenMargin = 4.0f;

int g_tray_menu_instances = 0;
bool g_tray_menu_class_registered = false;

// Lucide 24x24 icon paths: M=move L=line A/a=cw/ccw arc E=open Z=close
// S=segment R=rounded-rect C=circle.
constexpr std::array<std::pair<std::string_view, std::string_view>, 6>
    kIcons = {{
        {"show", "R 2 4 22 20 2 S 2 8 22 8 S 6 4 6 8 S 10 4 10 8"},
        {"newDiary",
         "M 12 3 L 5 3 a 3 5 2 L 3 19 a 5 21 2 L 19 21 a 21 19 2 L 21 12 E "
         "M 18.375 2.625 A 21.375 5.625 2.1213 L 12.362 14.639 "
         "A 11.509 15.144 2 L 8.636 15.984 A 8.016 15.364 0.5 "
         "L 8.856 12.491 A 9.362 11.639 2 Z"},
        {"sync",
         "M 3 12 A 12 3 9 A 18.74 5.74 9.75 L 21 8 E M 21 3 L 21 8 L 16 8 E "
         "M 21 12 A 12 21 9 A 5.26 18.26 9.75 L 3 16 E M 8 16 L 3 16 L 3 21 E"},
        {"lock", "R 3 10 21 22 2 M 7 10 L 7 7 A 17 7 5 L 17 10 E C 12 16 1"},
        {"settings",
         "M 9.671 4.136 A 14.33 4.136 2.34 a 17.649 6.051 2.34 "
         "A 19.979 10.084 2.34 a 19.979 13.915 2.34 A 17.649 17.948 2.34 "
         "a 14.33 19.863 2.34 A 9.671 19.863 2.34 a 6.351 17.948 2.34 "
         "A 4.021 13.915 2.34 a 4.021 10.084 2.34 A 6.35 6.051 2.34 "
         "a 9.671 4.136 2.34 Z C 12 12 3"},
        {"quit",
         "M 9 21 L 5 21 A 3 19 2 L 3 5 A 5 3 2 L 9 3 E "
         "M 16 17 L 21 12 L 16 7 E S 9 12 21 12"},
    }};

std::wstring Utf8ToUtf16(const std::string& utf8) {
  if (utf8.empty()) return {};
  const int n = ::MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  if (n <= 0) return {};
  std::wstring wide(static_cast<size_t>(n), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                        wide.data(), n);
  return wide;
}

D2D1_COLOR_F ArgbToD2D(int64_t argb, bool opaque = false) {
  const uint32_t c = static_cast<uint32_t>(argb);
  return D2D1::ColorF(((c >> 16) & 0xFF) / 255.0f, ((c >> 8) & 0xFF) / 255.0f,
                      (c & 0xFF) / 255.0f,
                      opaque ? 1.0f : ((c >> 24) & 0xFF) / 255.0f);
}

// Composites translucent border ARGB over raised ARGB for DWMWA_BORDER_COLOR.
COLORREF CompositeOverToColorRef(int64_t fg_argb, int64_t bg_argb) {
  const uint32_t fg = static_cast<uint32_t>(fg_argb);
  const uint32_t bg = static_cast<uint32_t>(bg_argb);
  const float fa = ((fg >> 24) & 0xFF) / 255.0f;
  auto ch = [&](int s) -> BYTE {
    const float v = ((fg >> s) & 0xFF) * fa + ((bg >> s) & 0xFF) * (1.0f - fa);
    return static_cast<BYTE>(std::clamp(static_cast<int>(std::lround(v)), 0, 255));
  };
  return RGB(ch(16), ch(8), ch(0));
}

D2D1_POINT_2F Pt(float x, float y) {
  return D2D1::Point2F(x * kIconScale, y * kIconScale);
}

D2D1_ARC_SEGMENT Arc(float x, float y, float r, bool cw) {
  return D2D1::ArcSegment(
      Pt(x, y), D2D1::SizeF(r * kIconScale, r * kIconScale), 0.0f,
      cw ? D2D1_SWEEP_DIRECTION_CLOCKWISE
         : D2D1_SWEEP_DIRECTION_COUNTER_CLOCKWISE,
      D2D1_ARC_SIZE_SMALL);
}

bool BuildIcon(ID2D1Factory* factory,
               std::string_view spec,
               Microsoft::WRL::ComPtr<ID2D1PathGeometry>* out) {
  Microsoft::WRL::ComPtr<ID2D1PathGeometry> geo;
  Microsoft::WRL::ComPtr<ID2D1GeometrySink> sink;
  if (FAILED(factory->CreatePathGeometry(&geo)) || FAILED(geo->Open(&sink))) {
    return false;
  }
  const char* p = spec.data();
  const char* const end = p + spec.size();
  auto num = [&]() -> float {
    while (p < end && *p == ' ') ++p;
    float v = 0.0f;
    p = std::from_chars(p, end, v).ptr;
    return v;
  };
  while (p < end) {
    while (p < end && *p == ' ') ++p;
    if (p >= end) break;
    switch (const char cmd = *p++) {
      case 'M': {
        const float x = num(), y = num();
        sink->BeginFigure(Pt(x, y), D2D1_FIGURE_BEGIN_HOLLOW);
        break;
      }
      case 'L': {
        const float x = num(), y = num();
        sink->AddLine(Pt(x, y));
        break;
      }
      case 'A':
      case 'a': {
        const float x = num(), y = num(), r = num();
        sink->AddArc(Arc(x, y, r, cmd == 'A'));
        break;
      }
      case 'E':
        sink->EndFigure(D2D1_FIGURE_END_OPEN);
        break;
      case 'Z':
        sink->EndFigure(D2D1_FIGURE_END_CLOSED);
        break;
      case 'S': {
        const float x1 = num(), y1 = num(), x2 = num(), y2 = num();
        sink->BeginFigure(Pt(x1, y1), D2D1_FIGURE_BEGIN_HOLLOW);
        sink->AddLine(Pt(x2, y2));
        sink->EndFigure(D2D1_FIGURE_END_OPEN);
        break;
      }
      case 'R': {
        const float l = num(), t = num(), r = num(), b = num(), rad = num();
        sink->BeginFigure(Pt(l + rad, t), D2D1_FIGURE_BEGIN_HOLLOW);
        sink->AddLine(Pt(r - rad, t));
        sink->AddArc(Arc(r, t + rad, rad, true));
        sink->AddLine(Pt(r, b - rad));
        sink->AddArc(Arc(r - rad, b, rad, true));
        sink->AddLine(Pt(l + rad, b));
        sink->AddArc(Arc(l, b - rad, rad, true));
        sink->AddLine(Pt(l, t + rad));
        sink->AddArc(Arc(l + rad, t, rad, true));
        sink->EndFigure(D2D1_FIGURE_END_CLOSED);
        break;
      }
      case 'C': {
        const float cx = num(), cy = num(), r = num();
        sink->BeginFigure(Pt(cx - r, cy), D2D1_FIGURE_BEGIN_HOLLOW);
        sink->AddArc(Arc(cx + r, cy, r, true));
        sink->AddArc(Arc(cx - r, cy, r, true));
        sink->EndFigure(D2D1_FIGURE_END_CLOSED);
        break;
      }
    }
  }
  if (FAILED(sink->Close())) return false;
  *out = std::move(geo);
  return true;
}

int ClampAxis(int pos, int size, int lo, int hi, int margin) {
  const int min_v = lo + margin, max_v = hi - margin - size;
  return max_v >= min_v ? std::clamp(pos, min_v, max_v) : lo;
}

}  // namespace

TrayMenu::TrayMenu() {
  ++g_tray_menu_instances;
}

TrayMenu::~TrayMenu() {
  Detach();
  if (--g_tray_menu_instances == 0 && g_tray_menu_class_registered) {
    ::UnregisterClassW(kTrayMenuClassName, ::GetModuleHandleW(nullptr));
    g_tray_menu_class_registered = false;
  }
}

void TrayMenu::Attach(flutter::BinaryMessenger* messenger) {
  Detach();
  messenger_ = messenger;
  if (messenger_) {
    moodiary_desktop::tray_menu::TrayMenuHost::SetUp(messenger_, this);
  }
}

void TrayMenu::Detach() {
  dismiss_on_deactivate_ = false;
  if (hwnd_ && ::GetCapture() == hwnd_) ::ReleaseCapture();
  if (hwnd_ && ::IsWindow(hwnd_)) {
    ::ShowWindow(hwnd_, SW_HIDE);
    ::SetWindowLongPtrW(hwnd_, GWLP_USERDATA, 0);
    ::DestroyWindow(hwnd_);
  }
  hwnd_ = nullptr;
  ResetInteraction();
  rows_.clear();

  DiscardDeviceResources();
  for (auto& icon : icons_) icon.Reset();
  icon_stroke_style_.Reset();
  ellipsis_sign_.Reset();
  text_format_.Reset();
  dwrite_factory_.Reset();
  d2d_factory_.Reset();

  ResolvePending(std::nullopt);
  if (messenger_) {
    moodiary_desktop::tray_menu::TrayMenuHost::SetUp(messenger_, nullptr);
    messenger_ = nullptr;
  }
}

void TrayMenu::Show(
    const flutter::EncodableList& items,
    const moodiary_desktop::tray_menu::TrayMenuPalette& palette,
    ReplyCallback result) {
  dismiss_on_deactivate_ = false;
  if (hwnd_ && ::GetCapture() == hwnd_) ::ReleaseCapture();
  ResolvePending(std::nullopt);

  if (items.empty()) {
    if (hwnd_ && ::IsWindow(hwnd_)) ::ShowWindow(hwnd_, SW_HIDE);
    if (result) result(std::optional<int64_t>(std::nullopt));
    return;
  }

  palette_ = {
      ArgbToD2D(palette.raised(), true),
      ArgbToD2D(palette.border()),
      CompositeOverToColorRef(palette.border(), palette.raised()),
      ArgbToD2D(palette.divider()),
      ArgbToD2D(palette.fill_hover()),
      ArgbToD2D(palette.fill_pressed()),
      ArgbToD2D(palette.text()),
      ArgbToD2D(palette.text_muted()),
      ArgbToD2D(palette.disabled_text()),
      ArgbToD2D(palette.danger_subtle()),
      ArgbToD2D(palette.danger_subtle_pressed()),
      ArgbToD2D(palette.danger_text()),
      palette.dark(),
  };

  rows_.clear();
  rows_.reserve(items.size());
  has_any_icon_ = false;
  for (const auto& entry : items) {
    const auto* custom = std::get_if<flutter::CustomEncodableValue>(&entry);
    if (!custom ||
        custom->type() != typeid(moodiary_desktop::tray_menu::TrayMenuItemData)) {
      continue;
    }
    const auto& data =
        std::any_cast<const moodiary_desktop::tray_menu::TrayMenuItemData&>(*custom);
    Row row;
    row.id = data.id();
    row.is_separator = data.is_separator();
    row.enabled = !row.is_separator && data.enabled();
    row.hover_destructive = !row.is_separator && data.hover_destructive();
    if (!row.is_separator) {
      row.label = Utf8ToUtf16(data.label());
      for (size_t i = 0; i < kIcons.size(); ++i) {
        if (data.icon() == kIcons[i].first) {
          row.icon = static_cast<int>(i);
          has_any_icon_ = true;
          break;
        }
      }
    }
    rows_.push_back(std::move(row));
  }

  if (rows_.empty() || !EnsureFactories() || !EnsureWindow()) {
    rows_.clear();
    if (result) result(std::optional<int64_t>(std::nullopt));
    return;
  }

  ResetInteraction();
  pending_reply_ = std::move(result);

  POINT cursor{};
  ::GetCursorPos(&cursor);
  UINT dpi_x = 96, dpi_y = 96;
  HMONITOR monitor = ::MonitorFromPoint(cursor, MONITOR_DEFAULTTONEAREST);
  dpi_ = (monitor &&
          SUCCEEDED(::GetDpiForMonitor(monitor, MDT_EFFECTIVE_DPI, &dpi_x, &dpi_y)) &&
          dpi_x > 0)
             ? dpi_x
             : 96;
  LayoutRows();
  ApplyWindowChrome();
  PositionAndShow(cursor);
}

std::optional<moodiary_desktop::tray_menu::FlutterError> TrayMenu::Hide() {
  Dismiss(std::nullopt);
  return std::nullopt;
}

bool TrayMenu::EnsureFactories() {
  if (!d2d_factory_ &&
      FAILED(::D2D1CreateFactory(
          D2D1_FACTORY_TYPE_SINGLE_THREADED, __uuidof(ID2D1Factory), nullptr,
          reinterpret_cast<void**>(d2d_factory_.ReleaseAndGetAddressOf())))) {
    return false;
  }
  if (!dwrite_factory_ &&
      FAILED(::DWriteCreateFactory(
          DWRITE_FACTORY_TYPE_SHARED, __uuidof(IDWriteFactory),
          reinterpret_cast<IUnknown**>(dwrite_factory_.ReleaseAndGetAddressOf())))) {
    return false;
  }
  if (!icon_stroke_style_ &&
      FAILED(d2d_factory_->CreateStrokeStyle(
          D2D1::StrokeStyleProperties(D2D1_CAP_STYLE_ROUND, D2D1_CAP_STYLE_ROUND,
                                      D2D1_CAP_STYLE_ROUND, D2D1_LINE_JOIN_ROUND),
          nullptr, 0, &icon_stroke_style_))) {
    return false;
  }
  if (!text_format_) {
    const wchar_t* family = L"Segoe UI";
    ComPtr<IDWriteFontCollection> fonts;
    UINT32 idx = 0;
    BOOL exists = FALSE;
    if (SUCCEEDED(dwrite_factory_->GetSystemFontCollection(&fonts, FALSE)) &&
        SUCCEEDED(fonts->FindFamilyName(L"Segoe UI Variable", &idx, &exists)) &&
        exists) {
      family = L"Segoe UI Variable";
    }
    if (FAILED(dwrite_factory_->CreateTextFormat(
            family, nullptr, DWRITE_FONT_WEIGHT_REGULAR,
            DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STRETCH_NORMAL, kFontSize,
            L"", &text_format_))) {
      return false;
    }
    text_format_->SetTextAlignment(DWRITE_TEXT_ALIGNMENT_LEADING);
    text_format_->SetParagraphAlignment(DWRITE_PARAGRAPH_ALIGNMENT_CENTER);
    text_format_->SetWordWrapping(DWRITE_WORD_WRAPPING_NO_WRAP);
    if (SUCCEEDED(dwrite_factory_->CreateEllipsisTrimmingSign(
            text_format_.Get(), &ellipsis_sign_))) {
      DWRITE_TRIMMING trimming{DWRITE_TRIMMING_GRANULARITY_CHARACTER, 0, 0};
      text_format_->SetTrimming(&trimming, ellipsis_sign_.Get());
    }
  }
  for (size_t i = 0; i < kIconCount; ++i) {
    if (!icons_[i] && !BuildIcon(d2d_factory_.Get(), kIcons[i].second, &icons_[i])) {
      return false;
    }
  }
  return true;
}

bool TrayMenu::EnsureWindow() {
  if (hwnd_ && ::IsWindow(hwnd_)) return true;
  const HINSTANCE instance = ::GetModuleHandleW(nullptr);
  if (!g_tray_menu_class_registered) {
    WNDCLASSEXW wc{sizeof(wc), CS_HREDRAW | CS_VREDRAW, &TrayMenu::WndProc, 0,
                   0,          instance,                nullptr,
                   ::LoadCursorW(nullptr, IDC_ARROW),   nullptr,
                   nullptr,    kTrayMenuClassName,      nullptr};
    if (::RegisterClassExW(&wc) == 0 &&
        ::GetLastError() != ERROR_CLASS_ALREADY_EXISTS) {
      return false;
    }
    g_tray_menu_class_registered = true;
  }
  hwnd_ = ::CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_TOPMOST,
                            kTrayMenuClassName, L"", WS_POPUP, 0, 0, 1, 1,
                            nullptr, nullptr, instance, this);
  return hwnd_ != nullptr;
}

bool TrayMenu::EnsureRenderTarget() {
  if (!d2d_factory_ || !hwnd_ || !::IsWindow(hwnd_)) return false;
  RECT client{};
  ::GetClientRect(hwnd_, &client);
  const auto size = D2D1::SizeU(
      static_cast<UINT32>(std::max<LONG>(1, client.right - client.left)),
      static_cast<UINT32>(std::max<LONG>(1, client.bottom - client.top)));
  if (!render_target_) {
    // Premultiplied alpha + opaque Clear avoids a 1px DWM shadow margin seam.
    const auto rt_props = D2D1::RenderTargetProperties(
        D2D1_RENDER_TARGET_TYPE_DEFAULT,
        D2D1::PixelFormat(DXGI_FORMAT_B8G8R8A8_UNORM,
                          D2D1_ALPHA_MODE_PREMULTIPLIED));
    if (FAILED(d2d_factory_->CreateHwndRenderTarget(
            rt_props, D2D1::HwndRenderTargetProperties(hwnd_, size),
            &render_target_)) ||
        FAILED(render_target_->CreateSolidColorBrush(palette_.text, &brush_))) {
      DiscardDeviceResources();
      return false;
    }
    render_target_->SetAntialiasMode(D2D1_ANTIALIAS_MODE_PER_PRIMITIVE);
    render_target_->SetTextAntialiasMode(D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE);
  } else {
    const auto cur = render_target_->GetPixelSize();
    if ((cur.width != size.width || cur.height != size.height) &&
        FAILED(render_target_->Resize(size))) {
      DiscardDeviceResources();
      return false;
    }
  }
  const float dpi_f = static_cast<float>(dpi_);
  render_target_->SetDpi(dpi_f, dpi_f);
  return true;
}

void TrayMenu::DiscardDeviceResources() {
  brush_.Reset();
  render_target_.Reset();
}

void TrayMenu::ApplyWindowChrome() {
  if (!hwnd_ || !::IsWindow(hwnd_)) return;
  Win32Window::ApplyDarkMode(hwnd_, palette_.dark);
  const DWORD corner = kDwmwcpRound;
  const HRESULT hr_corner = ::DwmSetWindowAttribute(
      hwnd_, kDwmwaWindowCornerPreference, &corner, sizeof(corner));
  const COLORREF border = palette_.border_colorref;
  const HRESULT hr_border = ::DwmSetWindowAttribute(
      hwnd_, kDwmwaBorderColor, &border, sizeof(border));
  draw_fallback_border_ = FAILED(hr_corner) || FAILED(hr_border);
  if (SUCCEEDED(hr_corner)) {
    const MARGINS margins{0, 0, 0, 1};
    ::DwmExtendFrameIntoClientArea(hwnd_, &margins);
  }
}

void TrayMenu::LayoutRows() {
  const float fixed_x = kOuterInset * 2.0f + kRowPaddingX * 2.0f +
                        (has_any_icon_ ? (kIconBox + kIconGap) : 0.0f);
  float max_label = 0.0f;
  for (auto& row : rows_) {
    row.text_layout.Reset();
    if (row.is_separator || row.label.empty()) continue;
    DWRITE_TEXT_METRICS m{};
    if (SUCCEEDED(dwrite_factory_->CreateTextLayout(
            row.label.c_str(), static_cast<UINT32>(row.label.size()),
            text_format_.Get(), 10000.0f, kRowHeight, &row.text_layout)) &&
        SUCCEEDED(row.text_layout->GetMetrics(&m))) {
      max_label = std::max(max_label, std::ceil(m.widthIncludingTrailingWhitespace));
    }
  }

  panel_width_dip_ =
      std::clamp(fixed_x + max_label + kLabelMeasurePad, kMinWidth, kMaxWidth);
  const float label_width = std::max(1.0f, panel_width_dip_ - fixed_x);

  float y = kOuterInset;
  for (size_t i = 0; i < rows_.size(); ++i) {
    Row& row = rows_[i];
    if (row.is_separator) {
      row.bounds = row.hit_bounds = D2D1::RectF(
          kDividerInsetX, y, panel_width_dip_ - kDividerInsetX, y + kDividerHeight);
      y += kDividerHeight;
      continue;
    }
    row.bounds = D2D1::RectF(kOuterInset, y, panel_width_dip_ - kOuterInset,
                             y + kRowHeight);
    const bool prev_item = i > 0 && !rows_[i - 1].is_separator;
    const bool next_item = i + 1 < rows_.size() && !rows_[i + 1].is_separator;
    const float half_gap = kRowSpacing * 0.5f;
    row.hit_bounds = D2D1::RectF(
        row.bounds.left, row.bounds.top - (prev_item ? half_gap : 0.0f),
        row.bounds.right, row.bounds.bottom + (next_item ? half_gap : 0.0f));
    if (row.text_layout) row.text_layout->SetMaxWidth(label_width);
    y += kRowHeight + (next_item ? kRowSpacing : 0.0f);
  }
  panel_height_dip_ = y + kOuterInset;
}

void TrayMenu::PositionAndShow(POINT cursor) {
  if (!hwnd_ || !::IsWindow(hwnd_)) return;
  MONITORINFO mi{sizeof(mi)};
  RECT work{};
  HMONITOR monitor = ::MonitorFromPoint(cursor, MONITOR_DEFAULTTONEAREST);
  if (monitor && ::GetMonitorInfoW(monitor, &mi)) {
    work = mi.rcWork;
  } else {
    ::SystemParametersInfoW(SPI_GETWORKAREA, 0, &work, 0);
  }

  const float scale = static_cast<float>(dpi_) / 96.0f;
  const int w = static_cast<int>(std::ceil(panel_width_dip_ * scale));
  const int h = static_cast<int>(std::ceil(panel_height_dip_ * scale));
  const int margin = static_cast<int>(std::round(kScreenMargin * scale));

  // Flip left if overflowing right; open above cursor unless clipped at top.
  const int x = ClampAxis(cursor.x + w > work.right - margin ? cursor.x - w : cursor.x,
                          w, work.left, work.right, margin);
  const int y = ClampAxis(cursor.y - h < work.top + margin ? cursor.y : cursor.y - h,
                          h, work.top, work.bottom, margin);

  dismiss_on_deactivate_ = false;
  ::SetWindowPos(hwnd_, HWND_TOPMOST, x, y, w, h, SWP_NOACTIVATE);
  ::ShowWindow(hwnd_, SW_SHOW);
  ::SetForegroundWindow(hwnd_);
  ::SetFocus(hwnd_);
  ::InvalidateRect(hwnd_, nullptr, FALSE);
  ::UpdateWindow(hwnd_);
  dismiss_on_deactivate_ = true;
}

void TrayMenu::Render() {
  if (!EnsureRenderTarget()) return;

  const float scale = static_cast<float>(dpi_) / 96.0f;
  const float icon_x = kOuterInset + kRowPaddingX;
  const float label_x = icon_x + (has_any_icon_ ? (kIconBox + kIconGap) : 0.0f);

  render_target_->BeginDraw();
  render_target_->SetTransform(D2D1::Matrix3x2F::Identity());
  render_target_->Clear(palette_.raised);

  for (size_t i = 0; i < rows_.size(); ++i) {
    const Row& row = rows_[i];
    if (row.is_separator) {
      const float line_y = std::round((row.bounds.top + kDividerMarginY) * scale) / scale;
      brush_->SetColor(palette_.divider);
      render_target_->FillRectangle(
          D2D1::RectF(row.bounds.left, line_y, row.bounds.right, line_y + kDividerThickness),
          brush_.Get());
      continue;
    }

    const int index = static_cast<int>(i);
    const bool active = row.enabled && index == active_index_;
    const bool pressed = active && index == pressed_index_;

    if (active) {
      const auto bg = row.hover_destructive
                          ? (pressed ? palette_.danger_subtle_pressed : palette_.danger_subtle)
                          : (pressed ? palette_.fill_pressed : palette_.fill_hover);
      brush_->SetColor(bg);
      render_target_->FillRoundedRectangle(
          D2D1::RoundedRect(row.bounds, kRowRadius, kRowRadius), brush_.Get());
    }

    const auto label_color =
        !row.enabled ? palette_.disabled_text
                     : (active && row.hover_destructive ? palette_.danger_text : palette_.text);
    const auto icon_color = active || !row.enabled ? label_color : palette_.text_muted;

    if (row.icon >= 0 && icons_[static_cast<size_t>(row.icon)]) {
      const float icon_y = row.bounds.top + (kRowHeight - kIconBox) * 0.5f;
      brush_->SetColor(icon_color);
      render_target_->SetTransform(D2D1::Matrix3x2F::Translation(icon_x, icon_y));
      render_target_->DrawGeometry(icons_[static_cast<size_t>(row.icon)].Get(),
                                   brush_.Get(), kIconStroke, icon_stroke_style_.Get());
      render_target_->SetTransform(D2D1::Matrix3x2F::Identity());
    }
    if (row.text_layout) {
      brush_->SetColor(label_color);
      render_target_->DrawTextLayout(D2D1::Point2F(label_x, row.bounds.top),
                                     row.text_layout.Get(), brush_.Get(),
                                     D2D1_DRAW_TEXT_OPTIONS_CLIP);
    }
  }

  if (draw_fallback_border_) {
    const float half_px = 0.5f / scale;
    brush_->SetColor(palette_.border);
    render_target_->DrawRectangle(
        D2D1::RectF(half_px, half_px, panel_width_dip_ - half_px,
                    panel_height_dip_ - half_px),
        brush_.Get(), 1.0f / scale);
  }

  if (render_target_->EndDraw() == D2DERR_RECREATE_TARGET) {
    DiscardDeviceResources();
    if (hwnd_ && ::IsWindow(hwnd_)) ::InvalidateRect(hwnd_, nullptr, FALSE);
  }
}

int TrayMenu::HitTestPx(int px_x, int px_y) const {
  const float inv = 96.0f / static_cast<float>(dpi_);
  const float x = static_cast<float>(px_x) * inv, y = static_cast<float>(px_y) * inv;
  for (size_t i = 0; i < rows_.size(); ++i) {
    const Row& r = rows_[i];
    if (!r.is_separator && r.enabled && x >= r.hit_bounds.left &&
        x <= r.hit_bounds.right && y >= r.hit_bounds.top && y <= r.hit_bounds.bottom) {
      return static_cast<int>(i);
    }
  }
  return -1;
}

bool TrayMenu::IsSelectable(int index) const {
  return index >= 0 && static_cast<size_t>(index) < rows_.size() &&
         !rows_[static_cast<size_t>(index)].is_separator &&
         rows_[static_cast<size_t>(index)].enabled;
}

void TrayMenu::MoveSelection(int delta, bool from_boundary) {
  const int count = static_cast<int>(rows_.size());
  if (count == 0) return;
  int cursor = (from_boundary || active_index_ < 0)
                   ? (delta > 0 ? -1 : count)
                   : active_index_;
  for (int step = 0; step < count; ++step) {
    cursor = (cursor + delta + count) % count;
    if (IsSelectable(cursor)) {
      if (active_index_ != cursor || pressed_index_ != -1) {
        active_index_ = cursor;
        pressed_index_ = -1;
        ::InvalidateRect(hwnd_, nullptr, FALSE);
      }
      return;
    }
  }
}

void TrayMenu::ResetInteraction() {
  tracking_mouse_ = has_last_mouse_ = false;
  active_index_ = pressed_index_ = -1;
}

void TrayMenu::Dismiss(std::optional<int64_t> selected_id) {
  dismiss_on_deactivate_ = false;
  if (hwnd_ && ::GetCapture() == hwnd_) ::ReleaseCapture();
  if (hwnd_ && ::IsWindow(hwnd_)) ::ShowWindow(hwnd_, SW_HIDE);
  ResetInteraction();
  ResolvePending(selected_id);
}

void TrayMenu::ResolvePending(std::optional<int64_t> selected_id) {
  if (!pending_reply_) return;
  auto reply = std::move(pending_reply_);
  pending_reply_ = nullptr;
  reply(selected_id);
}

LRESULT CALLBACK TrayMenu::WndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) noexcept {
  if (msg == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lp);
    ::SetWindowLongPtrW(hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(cs->lpCreateParams));
    return ::DefWindowProcW(hwnd, msg, wp, lp);
  }
  if (auto* self = reinterpret_cast<TrayMenu*>(::GetWindowLongPtrW(hwnd, GWLP_USERDATA))) {
    return self->HandleMessage(hwnd, msg, wp, lp);
  }
  return ::DefWindowProcW(hwnd, msg, wp, lp);
}

LRESULT TrayMenu::HandleMessage(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) noexcept {
  switch (msg) {
    case WM_ERASEBKGND:
      return 1;
    case WM_PAINT: {
      PAINTSTRUCT ps{};
      ::BeginPaint(hwnd, &ps);
      Render();
      ::EndPaint(hwnd, &ps);
      return 0;
    }
    case WM_MOUSEMOVE: {
      if (!tracking_mouse_) {
        TRACKMOUSEEVENT tme{sizeof(tme), TME_LEAVE, hwnd, 0};
        tracking_mouse_ = ::TrackMouseEvent(&tme) != FALSE;
      }
      const POINT pt{GET_X_LPARAM(lp), GET_Y_LPARAM(lp)};
      if (has_last_mouse_ && pt.x == last_mouse_.x && pt.y == last_mouse_.y) return 0;
      has_last_mouse_ = true;
      last_mouse_ = pt;
      const int hit = HitTestPx(pt.x, pt.y);
      const int next =
          pressed_index_ != -1 ? (hit == pressed_index_ ? pressed_index_ : -1) : hit;
      if (next != active_index_) {
        active_index_ = next;
        ::InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;
    }
    case WM_MOUSELEAVE:
      tracking_mouse_ = has_last_mouse_ = false;
      if (active_index_ != -1) {
        active_index_ = -1;
        ::InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;
    case WM_LBUTTONDOWN: {
      const int hit = HitTestPx(GET_X_LPARAM(lp), GET_Y_LPARAM(lp));
      if (hit != -1) {
        pressed_index_ = active_index_ = hit;
        ::SetCapture(hwnd);
        ::InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;
    }
    case WM_LBUTTONUP: {
      // Snapshot before ReleaseCapture: WM_CAPTURECHANGED clears pressed_index_.
      const int pressed = pressed_index_;
      pressed_index_ = -1;
      if (::GetCapture() == hwnd) ::ReleaseCapture();
      const int hit = HitTestPx(GET_X_LPARAM(lp), GET_Y_LPARAM(lp));
      if (pressed != -1 && hit == pressed && IsSelectable(pressed)) {
        Dismiss(rows_[static_cast<size_t>(pressed)].id);
      } else {
        active_index_ = hit;
        ::InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;
    }
    case WM_CAPTURECHANGED:
      if (pressed_index_ != -1) {
        pressed_index_ = -1;
        ::InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;
    case WM_KEYDOWN:
      switch (wp) {
        case VK_ESCAPE: Dismiss(std::nullopt); break;
        case VK_RETURN:
        case VK_SPACE:
          if (IsSelectable(active_index_)) {
            Dismiss(rows_[static_cast<size_t>(active_index_)].id);
          }
          break;
        case VK_DOWN: MoveSelection(1); break;
        case VK_UP: MoveSelection(-1); break;
        case VK_HOME: MoveSelection(1, true); break;
        case VK_END: MoveSelection(-1, true); break;
      }
      return 0;
    case WM_ACTIVATE:
      if (LOWORD(wp) == WA_INACTIVE && dismiss_on_deactivate_) Dismiss(std::nullopt);
      return 0;
    case WM_CANCELMODE:
    case WM_DISPLAYCHANGE:
      if (dismiss_on_deactivate_) Dismiss(std::nullopt);
      return 0;
    case WM_DPICHANGED: {
      if (const UINT new_dpi = HIWORD(wp); new_dpi > 0 && new_dpi != dpi_) {
        dpi_ = new_dpi;
        const float scale = static_cast<float>(dpi_) / 96.0f;
        const auto* r = reinterpret_cast<const RECT*>(lp);
        ::SetWindowPos(hwnd, nullptr, r ? r->left : 0, r ? r->top : 0,
                       static_cast<int>(std::ceil(panel_width_dip_ * scale)),
                       static_cast<int>(std::ceil(panel_height_dip_ * scale)),
                       SWP_NOZORDER | SWP_NOACTIVATE);
        ::InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;
    }
    case WM_NCDESTROY:
      ::SetWindowLongPtrW(hwnd, GWLP_USERDATA, 0);
      if (hwnd_ == hwnd) {
        hwnd_ = nullptr;
        dismiss_on_deactivate_ = false;
        ResetInteraction();
        DiscardDeviceResources();
        ResolvePending(std::nullopt);
      }
      return 0;
  }
  return ::DefWindowProcW(hwnd, msg, wp, lp);
}
