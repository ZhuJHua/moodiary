#include "tray_menu.h"

#include <dwmapi.h>
#include <shellscalingapi.h>

#include <algorithm>
#include <any>
#include <charconv>
#include <cmath>
#include <string_view>
#include <utility>

#include "win32_window.h"

namespace {

constexpr wchar_t kTrayMenuOwnerClassName[] =
    L"CN_YOOSS_MOODIARY_TRAY_MENU_OWNER";
constexpr UINT kMsgShowMenu = WM_APP + 1;
constexpr DWORD kDwmwaWindowCornerPreference = 33;
constexpr DWORD kDwmwaBorderColor = 34;
constexpr DWORD kDwmwcpRound = 2;

// Matches mui/menu_panel.dart pointer-density metrics in DIPs.
// #32768 adds a ~3 DIP non-client frame on each side; adding 1 DIP inside each
// owner-drawn row preserves the 4 DIP outer inset without altering menu chrome.
constexpr float kNcFrameDip = 3.0f;
constexpr float kItemInsetX = 1.0f;
constexpr float kOuterInset = kNcFrameDip + kItemInsetX;
constexpr float kMinWidth = 184.0f, kMaxWidth = 320.0f;
constexpr float kRowHeight = 30.0f, kRowSpacing = 3.0f;
constexpr float kRowPaddingX = 12.0f, kRowRadius = 8.0f;
constexpr float kIconBox = 16.0f, kIconGap = 10.0f;
constexpr float kIconStroke = 1.75f, kIconScale = kIconBox / 24.0f;
constexpr float kFontSize = 13.0f;
constexpr float kDividerInsetX = 8.0f, kDividerMarginY = 4.0f;
constexpr float kDividerThickness = 1.0f;
constexpr float kDividerHeight = kDividerMarginY * 2.0f + kDividerThickness;
constexpr float kLabelMeasurePad = 4.0f;

int g_tray_menu_instances = 0;
bool g_owner_class_registered = false;
TrayMenu* g_tracking_menu = nullptr;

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
         "A 4.021 13.915 2.34 a 4.021 10.084 2.34 A 6.351 6.051 2.34 "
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

COLORREF ArgbToColorRef(int64_t argb) {
  const uint32_t c = static_cast<uint32_t>(argb);
  return RGB((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF);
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

// Undocumented uxtheme ordinals (Win10 1903+ / Win11) switch native #32768
// menu chrome and DWM shadows to match dark/light mode.
void ApplyUxThemeMenuMode(bool dark) {
  HMODULE uxtheme = ::GetModuleHandleW(L"uxtheme.dll");
  if (!uxtheme) {
    uxtheme = ::LoadLibraryExW(L"uxtheme.dll", nullptr,
                               LOAD_LIBRARY_SEARCH_SYSTEM32);
  }
  if (!uxtheme) return;
  using SetPreferredAppModeFn = int(WINAPI*)(int);
  using FlushMenuThemesFn = void(WINAPI*)();
  auto set_mode = reinterpret_cast<SetPreferredAppModeFn>(
      ::GetProcAddress(uxtheme, MAKEINTRESOURCEA(135)));
  auto flush = reinterpret_cast<FlushMenuThemesFn>(
      ::GetProcAddress(uxtheme, MAKEINTRESOURCEA(136)));
  if (set_mode) set_mode(dark ? 2 /*ForceDark*/ : 3 /*ForceLight*/);
  if (flush) flush();
}

int MenuCheckWidthForDpi(UINT dpi) {
  using GetSystemMetricsForDpiFn = int(WINAPI*)(int, UINT);
  if (HMODULE user32 = ::GetModuleHandleW(L"user32.dll")) {
    auto fn = reinterpret_cast<GetSystemMetricsForDpiFn>(
        ::GetProcAddress(user32, "GetSystemMetricsForDpi"));
    if (fn) return fn(SM_CXMENUCHECK, dpi);
  }
  return ::GetSystemMetrics(SM_CXMENUCHECK);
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

}  // namespace

TrayMenu::TrayMenu() {
  ++g_tray_menu_instances;
}

TrayMenu::~TrayMenu() {
  *alive_ = false;
  Detach();
  if (--g_tray_menu_instances == 0 && g_owner_class_registered) {
    ::UnregisterClassW(kTrayMenuOwnerClassName, ::GetModuleHandleW(nullptr));
    g_owner_class_registered = false;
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
  if (messenger_) {
    moodiary_desktop::tray_menu::TrayMenuHost::SetUp(messenger_, nullptr);
    messenger_ = nullptr;
  }
  ++generation_;
  ResolvePending(std::nullopt);
  if (in_menu_loop_) {
    destroy_after_loop_ = true;
    ::EndMenu();
    if (!*alive_) {
      UnhookMenuWindow();
      if (hwnd_ && ::IsWindow(hwnd_)) {
        ::SetWindowLongPtrW(hwnd_, GWLP_USERDATA, 0);
        ::DestroyWindow(hwnd_);
      }
      hwnd_ = nullptr;
      DestroyBrushes();
    }
    return;
  }

  UnhookMenuWindow();
  if (hwnd_ && ::IsWindow(hwnd_)) {
    ::SetWindowLongPtrW(hwnd_, GWLP_USERDATA, 0);
    ::DestroyWindow(hwnd_);
  }
  hwnd_ = nullptr;
  rows_.clear();
  DestroyBrushes();
  DiscardDeviceResources();
  for (auto& icon : icons_) icon.Reset();
  icon_stroke_style_.Reset();
  ellipsis_sign_.Reset();
  text_format_.Reset();
  dwrite_factory_.Reset();
  d2d_factory_.Reset();
}

void TrayMenu::Show(
    const flutter::EncodableList& items,
    const moodiary_desktop::tray_menu::TrayMenuPalette& palette,
    ReplyCallback result) {
  ++generation_;
  ResolvePending(std::nullopt);
  if (in_menu_loop_) ::EndMenu();

  if (items.empty()) {
    if (result) result(std::optional<int64_t>(std::nullopt));
    return;
  }

  palette_ = {
      ArgbToD2D(palette.raised(), true),
      ArgbToColorRef(palette.raised()),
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
        custom->type() !=
            typeid(moodiary_desktop::tray_menu::TrayMenuItemData)) {
      continue;
    }
    const auto& data =
        std::any_cast<const moodiary_desktop::tray_menu::TrayMenuItemData&>(
            *custom);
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

  if (rows_.empty() || !EnsureFactories() || !EnsureOwnerWindow()) {
    rows_.clear();
    if (result) result(std::optional<int64_t>(std::nullopt));
    return;
  }

  ::GetCursorPos(&pending_cursor_);
  pending_reply_ = std::move(result);
  // Defer TrackPopupMenuEx out of the Pigeon callback so the modal menu loop
  // runs from the Win32 message queue and can unwind cleanly on Hide/Detach.
  ::PostMessageW(hwnd_, kMsgShowMenu, static_cast<WPARAM>(generation_), 0);
}

std::optional<moodiary_desktop::tray_menu::FlutterError> TrayMenu::Hide() {
  ++generation_;
  ResolvePending(std::nullopt);
  if (in_menu_loop_) ::EndMenu();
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
          reinterpret_cast<IUnknown**>(
              dwrite_factory_.ReleaseAndGetAddressOf())))) {
    return false;
  }
  if (!icon_stroke_style_ &&
      FAILED(d2d_factory_->CreateStrokeStyle(
          D2D1::StrokeStyleProperties(D2D1_CAP_STYLE_ROUND, D2D1_CAP_STYLE_ROUND,
                                      D2D1_CAP_STYLE_ROUND,
                                      D2D1_LINE_JOIN_ROUND),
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
    if (!icons_[i] &&
        !BuildIcon(d2d_factory_.Get(), kIcons[i].second, &icons_[i])) {
      return false;
    }
  }
  return true;
}

bool TrayMenu::EnsureOwnerWindow() {
  if (hwnd_ && ::IsWindow(hwnd_)) return true;
  const HINSTANCE instance = ::GetModuleHandleW(nullptr);
  if (!g_owner_class_registered) {
    WNDCLASSEXW wc{sizeof(wc),
                   0,
                   &TrayMenu::OwnerWndProc,
                   0,
                   0,
                   instance,
                   nullptr,
                   ::LoadCursorW(nullptr, IDC_ARROW),
                   nullptr,
                   nullptr,
                   kTrayMenuOwnerClassName,
                   nullptr};
    if (::RegisterClassExW(&wc) == 0 &&
        ::GetLastError() != ERROR_CLASS_ALREADY_EXISTS) {
      return false;
    }
    g_owner_class_registered = true;
  }
  hwnd_ = ::CreateWindowExW(WS_EX_TOOLWINDOW, kTrayMenuOwnerClassName, L"",
                            WS_POPUP, 0, 0, 0, 0, nullptr, nullptr, instance,
                            this);
  return hwnd_ != nullptr;
}

bool TrayMenu::EnsureRenderTarget() {
  if (!d2d_factory_) return false;
  if (!render_target_) {
    const auto props = D2D1::RenderTargetProperties(
        D2D1_RENDER_TARGET_TYPE_DEFAULT,
        D2D1::PixelFormat(DXGI_FORMAT_B8G8R8A8_UNORM, D2D1_ALPHA_MODE_IGNORE));
    if (FAILED(d2d_factory_->CreateDCRenderTarget(&props, &render_target_)) ||
        FAILED(render_target_->CreateSolidColorBrush(palette_.text, &brush_))) {
      DiscardDeviceResources();
      return false;
    }
    render_target_->SetAntialiasMode(D2D1_ANTIALIAS_MODE_PER_PRIMITIVE);
    render_target_->SetTextAntialiasMode(D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE);
  }
  const float dpi_f = static_cast<float>(dpi_);
  render_target_->SetDpi(dpi_f, dpi_f);
  return true;
}

void TrayMenu::DiscardDeviceResources() {
  brush_.Reset();
  render_target_.Reset();
}

void TrayMenu::DestroyBrushes() {
  if (bg_brush_) {
    ::DeleteObject(bg_brush_);
    bg_brush_ = nullptr;
  }
  if (border_brush_) {
    ::DeleteObject(border_brush_);
    border_brush_ = nullptr;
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
      max_label =
          std::max(max_label, std::ceil(m.widthIncludingTrailingWhitespace));
    }
  }

  panel_width_dip_ =
      std::clamp(fixed_x + max_label + kLabelMeasurePad, kMinWidth, kMaxWidth);
  const float label_width = std::max(1.0f, panel_width_dip_ - fixed_x);

  float total_h = kNcFrameDip * 2.0f;
  for (size_t i = 0; i < rows_.size(); ++i) {
    Row& row = rows_[i];
    if (row.is_separator) {
      row.top_pad_dip = 0.0f;
      row.bottom_pad_dip = 0.0f;
      row.height_dip = kDividerHeight;
    } else {
      const bool prev_item = i > 0 && !rows_[i - 1].is_separator;
      const bool next_item = i + 1 < rows_.size() && !rows_[i + 1].is_separator;
      row.top_pad_dip = prev_item ? kRowSpacing * 0.5f : 0.0f;
      row.bottom_pad_dip = next_item ? kRowSpacing * 0.5f : 0.0f;
      row.height_dip = kRowHeight + row.top_pad_dip + row.bottom_pad_dip;
      if (row.text_layout) row.text_layout->SetMaxWidth(label_width);
    }
    total_h += row.height_dip;
  }
  panel_height_dip_ = total_h;
}

void TrayMenu::RunMenuLoop(uint64_t generation) {
  if (generation != generation_ || rows_.empty() || !hwnd_ ||
      !::IsWindow(hwnd_)) {
    return;
  }

  const POINT cursor = pending_cursor_;
  UINT dpi_x = 96, dpi_y = 96;
  HMONITOR monitor = ::MonitorFromPoint(cursor, MONITOR_DEFAULTTONEAREST);
  dpi_ = (monitor &&
          SUCCEEDED(::GetDpiForMonitor(monitor, MDT_EFFECTIVE_DPI, &dpi_x,
                                       &dpi_y)) &&
          dpi_x > 0)
             ? dpi_x
             : 96;

  LayoutRows();
  ApplyUxThemeMenuMode(palette_.dark);

  // Move the hidden owner onto the cursor's monitor so #32768 inherits its DPI.
  ::SetWindowPos(hwnd_, nullptr, cursor.x, cursor.y, 0, 0,
                 SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_HIDEWINDOW);

  DestroyBrushes();
  bg_brush_ = ::CreateSolidBrush(palette_.raised_colorref);
  border_brush_ = ::CreateSolidBrush(palette_.border_colorref);

  HMENU hmenu = ::CreatePopupMenu();
  if (!hmenu) {
    ResolvePending(std::nullopt);
    return;
  }

  MENUINFO mi{sizeof(mi)};
  mi.fMask = MIM_BACKGROUND | MIM_STYLE;
  mi.dwStyle = MNS_NOCHECK;
  mi.hbrBack = bg_brush_;
  ::SetMenuInfo(hmenu, &mi);

  for (size_t i = 0; i < rows_.size(); ++i) {
    const Row& row = rows_[i];
    MENUITEMINFOW mii{sizeof(mii)};
    mii.fMask = MIIM_FTYPE | MIIM_STATE | MIIM_ID | MIIM_DATA;
    mii.fType = MFT_OWNERDRAW | (row.is_separator ? MFT_SEPARATOR : 0u);
    mii.fState = row.enabled ? MFS_ENABLED : MFS_DISABLED;
    // 1-based command ID so row.id == 0 is distinct from TrackPopupMenuEx == 0.
    mii.wID = static_cast<UINT>(i + 1);
    mii.dwItemData = static_cast<ULONG_PTR>(i);
    ::InsertMenuItemW(hmenu, static_cast<UINT>(i), TRUE, &mii);
  }

  MONITORINFO mon_info{sizeof(mon_info)};
  RECT work{};
  if (monitor && ::GetMonitorInfoW(monitor, &mon_info)) {
    work = mon_info.rcWork;
  } else {
    ::SystemParametersInfoW(SPI_GETWORKAREA, 0, &work, 0);
  }
  const float scale = static_cast<float>(dpi_) / 96.0f;
  const int w_px = static_cast<int>(std::ceil(panel_width_dip_ * scale));
  const int h_px = static_cast<int>(std::ceil(panel_height_dip_ * scale));

  UINT flags = TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_NONOTIFY;
  flags |= (cursor.x + w_px > work.right) ? TPM_RIGHTALIGN : TPM_LEFTALIGN;
  flags |= (cursor.y - h_px < work.top) ? TPM_TOPALIGN : TPM_BOTTOMALIGN;

  const auto alive = alive_;
  in_menu_loop_ = true;
  destroy_after_loop_ = false;
  g_tracking_menu = this;
  HHOOK hook = ::SetWindowsHookExW(WH_CALLWNDPROC, &TrayMenu::CallWndHookProc,
                                   nullptr, ::GetCurrentThreadId());

  ::SetForegroundWindow(hwnd_);
  const BOOL cmd = ::TrackPopupMenuEx(hmenu, flags, cursor.x, cursor.y, hwnd_,
                                      nullptr);
  ::PostMessageW(hwnd_, WM_NULL, 0, 0);

  if (hook) ::UnhookWindowsHookEx(hook);
  ::DestroyMenu(hmenu);

  if (!*alive) {
    if (g_tracking_menu == this) g_tracking_menu = nullptr;
    return;
  }

  UnhookMenuWindow();
  if (g_tracking_menu == this) g_tracking_menu = nullptr;
  in_menu_loop_ = false;

  if (generation == generation_) {
    std::optional<int64_t> selected;
    if (cmd > 0) {
      const size_t idx = static_cast<size_t>(cmd - 1);
      if (idx < rows_.size() && !rows_[idx].is_separator && rows_[idx].enabled) {
        selected = rows_[idx].id;
      }
    }
    ResolvePending(selected);
  }

  if (destroy_after_loop_) {
    destroy_after_loop_ = false;
    Detach();
  }
}

void TrayMenu::HandleMeasureItem(MEASUREITEMSTRUCT& mis) const {
  const size_t idx = static_cast<size_t>(mis.itemData);
  if (idx >= rows_.size()) return;
  const float scale = static_cast<float>(dpi_) / 96.0f;
  const int client_w = static_cast<int>(
      std::ceil((panel_width_dip_ - kNcFrameDip * 2.0f) * scale));
  // USER32 adds SM_CXMENUCHECK to owner-drawn itemWidth even with MNS_NOCHECK.
  const int extra = MenuCheckWidthForDpi(dpi_);
  mis.itemWidth = static_cast<UINT>(std::max<int>(1, client_w - extra));
  mis.itemHeight =
      static_cast<UINT>(std::max<int>(1, static_cast<int>(std::lround(
                                             rows_[idx].height_dip * scale))));
}

void TrayMenu::HandleDrawItem(const DRAWITEMSTRUCT& dis) {
  const size_t idx = static_cast<size_t>(dis.itemData);
  if (idx >= rows_.size() || !EnsureRenderTarget()) return;

  const RECT& rc = dis.rcItem;
  if (rc.right <= rc.left || rc.bottom <= rc.top) return;
  if (FAILED(render_target_->BindDC(dis.hDC, &rc))) return;

  const float inv = 96.0f / static_cast<float>(dpi_);
  const float scale = static_cast<float>(dpi_) / 96.0f;
  const float w_dip = static_cast<float>(rc.right - rc.left) * inv;
  const float h_dip = static_cast<float>(rc.bottom - rc.top) * inv;
  const Row& row = rows_[idx];

  render_target_->BeginDraw();
  render_target_->SetTransform(D2D1::Matrix3x2F::Identity());
  render_target_->Clear(palette_.raised);

  if (row.is_separator) {
    const float inset = std::max(0.0f, kDividerInsetX - kNcFrameDip);
    const float line_y =
        std::round(((h_dip - kDividerThickness) * 0.5f) * scale) / scale;
    brush_->SetColor(palette_.divider);
    render_target_->FillRectangle(
        D2D1::RectF(inset, line_y, std::max(inset, w_dip - inset),
                    line_y + kDividerThickness),
        brush_.Get());
  } else {
    const D2D1_RECT_F pill = D2D1::RectF(
        kItemInsetX, row.top_pad_dip, std::max(kItemInsetX, w_dip - kItemInsetX),
        std::max(row.top_pad_dip, h_dip - row.bottom_pad_dip));
    const bool active = row.enabled && (dis.itemState & ODS_SELECTED) != 0;
    const bool pressed = active && (::GetKeyState(VK_LBUTTON) < 0);

    if (active) {
      const auto bg = row.hover_destructive
                          ? (pressed ? palette_.danger_subtle_pressed
                                     : palette_.danger_subtle)
                          : (pressed ? palette_.fill_pressed
                                     : palette_.fill_hover);
      brush_->SetColor(bg);
      render_target_->FillRoundedRectangle(
          D2D1::RoundedRect(pill, kRowRadius, kRowRadius), brush_.Get());
    }

    const auto label_color =
        !row.enabled
            ? palette_.disabled_text
            : (active && row.hover_destructive ? palette_.danger_text
                                               : palette_.text);
    const auto icon_color =
        active || !row.enabled ? label_color : palette_.text_muted;

    const float icon_x = kItemInsetX + kRowPaddingX;
    const float label_x =
        icon_x + (has_any_icon_ ? (kIconBox + kIconGap) : 0.0f);

    if (row.icon >= 0 && icons_[static_cast<size_t>(row.icon)]) {
      const float icon_y = pill.top + (kRowHeight - kIconBox) * 0.5f;
      brush_->SetColor(icon_color);
      render_target_->SetTransform(
          D2D1::Matrix3x2F::Translation(icon_x, icon_y));
      render_target_->DrawGeometry(icons_[static_cast<size_t>(row.icon)].Get(),
                                   brush_.Get(), kIconStroke,
                                   icon_stroke_style_.Get());
      render_target_->SetTransform(D2D1::Matrix3x2F::Identity());
    }
    if (row.text_layout) {
      const float max_w = std::max(1.0f, pill.right - kRowPaddingX - label_x);
      row.text_layout->SetMaxWidth(max_w);
      brush_->SetColor(label_color);
      render_target_->DrawTextLayout(D2D1::Point2F(label_x, pill.top),
                                     row.text_layout.Get(), brush_.Get(),
                                     D2D1_DRAW_TEXT_OPTIONS_CLIP);
    }
  }

  if (render_target_->EndDraw() == D2DERR_RECREATE_TARGET) {
    DiscardDeviceResources();
  }
}

void TrayMenu::HookMenuWindow(HWND menu_hwnd) {
  if (!menu_hwnd || menu_hwnd == hooked_menu_hwnd_) return;
  UnhookMenuWindow();

  Win32Window::ApplyDarkMode(menu_hwnd, palette_.dark);
  const DWORD corner = kDwmwcpRound;
  const HRESULT hr_corner = ::DwmSetWindowAttribute(
      menu_hwnd, kDwmwaWindowCornerPreference, &corner, sizeof(corner));
  const COLORREF border = palette_.border_colorref;
  const HRESULT hr_border = ::DwmSetWindowAttribute(
      menu_hwnd, kDwmwaBorderColor, &border, sizeof(border));
  draw_fallback_border_ = FAILED(hr_corner) || FAILED(hr_border);

  auto prev = reinterpret_cast<WNDPROC>(::SetWindowLongPtrW(
      menu_hwnd, GWLP_WNDPROC, reinterpret_cast<LONG_PTR>(&TrayMenu::MenuWndProc)));
  if (prev && prev != &TrayMenu::MenuWndProc) {
    hooked_menu_hwnd_ = menu_hwnd;
    orig_menu_proc_ = prev;
  }
}

void TrayMenu::UnhookMenuWindow() {
  if (hooked_menu_hwnd_ && orig_menu_proc_ && ::IsWindow(hooked_menu_hwnd_)) {
    auto cur = reinterpret_cast<WNDPROC>(
        ::GetWindowLongPtrW(hooked_menu_hwnd_, GWLP_WNDPROC));
    if (cur == &TrayMenu::MenuWndProc) {
      ::SetWindowLongPtrW(hooked_menu_hwnd_, GWLP_WNDPROC,
                          reinterpret_cast<LONG_PTR>(orig_menu_proc_));
    }
  }
  hooked_menu_hwnd_ = nullptr;
  orig_menu_proc_ = nullptr;
}

void TrayMenu::PaintMenuNonClient(HWND menu_hwnd, HDC target_dc) const {
  if (!bg_brush_) return;
  HDC hdc = target_dc ? target_dc : ::GetWindowDC(menu_hwnd);
  if (!hdc) return;

  RECT wr{}, cr{};
  ::GetWindowRect(menu_hwnd, &wr);
  ::GetClientRect(menu_hwnd, &cr);
  POINT client_origin{0, 0};
  ::ClientToScreen(menu_hwnd, &client_origin);
  ::OffsetRect(&cr, client_origin.x - wr.left, client_origin.y - wr.top);

  const int saved = ::SaveDC(hdc);
  ::ExcludeClipRect(hdc, cr.left, cr.top, cr.right, cr.bottom);
  RECT full{0, 0, wr.right - wr.left, wr.bottom - wr.top};
  ::FillRect(hdc, &full, bg_brush_);
  if (draw_fallback_border_ && border_brush_) {
    ::FrameRect(hdc, &full, border_brush_);
  }
  ::RestoreDC(hdc, saved);

  if (!target_dc) ::ReleaseDC(menu_hwnd, hdc);
}

void TrayMenu::ResolvePending(std::optional<int64_t> selected_id) {
  if (!pending_reply_) return;
  auto reply = std::move(pending_reply_);
  pending_reply_ = nullptr;
  reply(selected_id);
}

LRESULT CALLBACK TrayMenu::CallWndHookProc(int code,
                                           WPARAM wp,
                                           LPARAM lp) noexcept {
  if (code == HC_ACTION && g_tracking_menu && lp != 0) {
    const auto* cwp = reinterpret_cast<const CWPSTRUCT*>(lp);
    if (cwp->hwnd && cwp->hwnd != g_tracking_menu->hooked_menu_hwnd_) {
      wchar_t cls[16] = {};
      if (::GetClassNameW(cwp->hwnd, cls, static_cast<int>(std::size(cls))) >
              0 &&
          std::wstring_view(cls) == L"#32768") {
        g_tracking_menu->HookMenuWindow(cwp->hwnd);
      }
    }
  }
  return ::CallNextHookEx(nullptr, code, wp, lp);
}

LRESULT CALLBACK TrayMenu::MenuWndProc(HWND hwnd,
                                       UINT msg,
                                       WPARAM wp,
                                       LPARAM lp) noexcept {
  TrayMenu* self = g_tracking_menu;
  if (!self || self->hooked_menu_hwnd_ != hwnd || !self->orig_menu_proc_) {
    return ::DefWindowProcW(hwnd, msg, wp, lp);
  }
  WNDPROC orig = self->orig_menu_proc_;

  switch (msg) {
    case WM_NCPAINT:
      self->PaintMenuNonClient(hwnd, nullptr);
      return 0;
    case WM_ERASEBKGND:
      if (self->bg_brush_) {
        RECT cr{};
        ::GetClientRect(hwnd, &cr);
        ::FillRect(reinterpret_cast<HDC>(wp), &cr, self->bg_brush_);
        return 1;
      }
      break;
    case WM_PRINT: {
      const LRESULT res = ::CallWindowProcW(orig, hwnd, msg, wp, lp);
      if ((lp & PRF_NONCLIENT) != 0) {
        self->PaintMenuNonClient(hwnd, reinterpret_cast<HDC>(wp));
      }
      return res;
    }
    case WM_NCDESTROY:
      self->UnhookMenuWindow();
      return ::CallWindowProcW(orig, hwnd, msg, wp, lp);
  }
  return ::CallWindowProcW(orig, hwnd, msg, wp, lp);
}

LRESULT CALLBACK TrayMenu::OwnerWndProc(HWND hwnd,
                                        UINT msg,
                                        WPARAM wp,
                                        LPARAM lp) noexcept {
  if (msg == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lp);
    ::SetWindowLongPtrW(hwnd, GWLP_USERDATA,
                        reinterpret_cast<LONG_PTR>(cs->lpCreateParams));
    return ::DefWindowProcW(hwnd, msg, wp, lp);
  }
  if (auto* self =
          reinterpret_cast<TrayMenu*>(::GetWindowLongPtrW(hwnd, GWLP_USERDATA))) {
    return self->HandleOwnerMessage(hwnd, msg, wp, lp);
  }
  return ::DefWindowProcW(hwnd, msg, wp, lp);
}

LRESULT TrayMenu::HandleOwnerMessage(HWND hwnd,
                                     UINT msg,
                                     WPARAM wp,
                                     LPARAM lp) noexcept {
  switch (msg) {
    case kMsgShowMenu:
      RunMenuLoop(static_cast<uint64_t>(wp));
      return 0;
    case WM_MEASUREITEM:
      if (lp != 0) {
        auto* mis = reinterpret_cast<MEASUREITEMSTRUCT*>(lp);
        if (mis->CtlType == ODT_MENU) {
          HandleMeasureItem(*mis);
          return TRUE;
        }
      }
      return 0;
    case WM_DRAWITEM:
      if (lp != 0) {
        const auto* dis = reinterpret_cast<const DRAWITEMSTRUCT*>(lp);
        if (dis->CtlType == ODT_MENU) {
          HandleDrawItem(*dis);
          return TRUE;
        }
      }
      return 0;
    case WM_NCDESTROY:
      ::SetWindowLongPtrW(hwnd, GWLP_USERDATA, 0);
      if (hwnd_ == hwnd) hwnd_ = nullptr;
      return 0;
  }
  return ::DefWindowProcW(hwnd, msg, wp, lp);
}
