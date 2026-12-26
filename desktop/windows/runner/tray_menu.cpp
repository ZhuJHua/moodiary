#include "tray_menu.h"

#include <dwmapi.h>
#include <shellscalingapi.h>
#include <windowsx.h>

#include <algorithm>
#include <any>
#include <cmath>
#include <utility>

#include "win32_window.h"

namespace {

constexpr const wchar_t kTrayMenuClassName[] =
    L"CN_YOOSS_MOODIARY_TRAY_MENU";

constexpr DWORD kDwmwaWindowCornerPreference = 33;
constexpr DWORD kDwmwaBorderColor = 34;
constexpr DWORD kDwmwcpRound = 2;

// Exact mui/menu_panel.dart pointer-density metrics in DIPs.
constexpr float kOuterInsetX = 4.0f;
constexpr float kOuterInsetY = 4.0f;
constexpr float kMinWidthDip = 184.0f;
constexpr float kMaxWidthDip = 320.0f;
constexpr float kRowHeightDip = 30.0f;
constexpr float kRowSpacingDip = 3.0f;
constexpr float kRowPaddingX = 12.0f;
constexpr float kRowRadiusDip = 8.0f;
constexpr float kIconBoxDip = 16.0f;
constexpr float kIconLabelGapDip = 10.0f;
constexpr float kIconStrokeWidthDip = 1.75f;
constexpr float kIconScale = kIconBoxDip / 24.0f;
constexpr float kFontSizeDip = 13.0f;
constexpr float kDividerInsetX = 8.0f;
constexpr float kDividerMarginY = 4.0f;
constexpr float kDividerThicknessDip = 1.0f;
constexpr float kDividerTotalHeightDip =
    kDividerMarginY * 2.0f + kDividerThicknessDip;
constexpr float kLabelMeasurePaddingDip = 4.0f;
constexpr float kScreenEdgeMarginDip = 4.0f;

int g_tray_menu_instances = 0;
bool g_tray_menu_class_registered = false;

std::wstring Utf8ToUtf16(const std::string& utf8) {
  if (utf8.empty()) {
    return {};
  }
  const int needed = ::MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  if (needed <= 0) {
    return {};
  }
  std::wstring wide(static_cast<size_t>(needed), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                        wide.data(), needed);
  return wide;
}

D2D1_COLOR_F ArgbToD2D(int64_t argb) {
  const uint32_t c = static_cast<uint32_t>(argb);
  const float a = static_cast<float>((c >> 24) & 0xFF) / 255.0f;
  const float r = static_cast<float>((c >> 16) & 0xFF) / 255.0f;
  const float g = static_cast<float>((c >> 8) & 0xFF) / 255.0f;
  const float b = static_cast<float>(c & 0xFF) / 255.0f;
  return D2D1::ColorF(r, g, b, a);
}

// Composites a possibly translucent ARGB foreground over an opaque ARGB
// background into a Win32 COLORREF (0x00BBGGRR) for DWMWA_BORDER_COLOR.
COLORREF CompositeOverToColorRef(int64_t fg_argb, int64_t bg_argb) {
  const uint32_t fg = static_cast<uint32_t>(fg_argb);
  const uint32_t bg = static_cast<uint32_t>(bg_argb);
  const float fa = static_cast<float>((fg >> 24) & 0xFF) / 255.0f;
  const float inv = 1.0f - fa;
  auto blend = [&](int shift) -> BYTE {
    const float fc = static_cast<float>((fg >> shift) & 0xFF);
    const float bc = static_cast<float>((bg >> shift) & 0xFF);
    const int value = static_cast<int>(std::lround(fc * fa + bc * inv));
    return static_cast<BYTE>(std::clamp(value, 0, 255));
  };
  return RGB(blend(16), blend(8), blend(0));
}

UINT GetDpiForMonitorSafe(HMONITOR monitor) {
  if (monitor != nullptr) {
    UINT dpi_x = 96;
    UINT dpi_y = 96;
    if (SUCCEEDED(
            ::GetDpiForMonitor(monitor, MDT_EFFECTIVE_DPI, &dpi_x, &dpi_y)) &&
        dpi_x > 0) {
      return dpi_x;
    }
  }
  return 96;
}

D2D1_POINT_2F IconPt(float x, float y) {
  return D2D1::Point2F(x * kIconScale, y * kIconScale);
}

D2D1_ARC_SEGMENT IconArc(float x,
                         float y,
                         float rx,
                         float ry,
                         bool clockwise) {
  return D2D1::ArcSegment(
      IconPt(x, y), D2D1::SizeF(rx * kIconScale, ry * kIconScale), 0.0f,
      clockwise ? D2D1_SWEEP_DIRECTION_CLOCKWISE
                : D2D1_SWEEP_DIRECTION_COUNTER_CLOCKWISE,
      D2D1_ARC_SIZE_SMALL);
}

}  // namespace

TrayMenu::TrayMenu() {
  ++g_tray_menu_instances;
}

TrayMenu::~TrayMenu() {
  Detach();
  --g_tray_menu_instances;
  if (g_tray_menu_instances == 0 && g_tray_menu_class_registered) {
    ::UnregisterClassW(kTrayMenuClassName, ::GetModuleHandleW(nullptr));
    g_tray_menu_class_registered = false;
  }
}

void TrayMenu::Attach(flutter::BinaryMessenger* messenger) {
  Detach();
  messenger_ = messenger;
  if (messenger_ != nullptr) {
    moodiary_desktop::tray_menu::TrayMenuHost::SetUp(messenger_, this);
  }
}

void TrayMenu::Detach() {
  dismiss_on_deactivate_ = false;
  if (hwnd_ != nullptr && ::GetCapture() == hwnd_) {
    ::ReleaseCapture();
  }
  if (hwnd_ != nullptr && ::IsWindow(hwnd_)) {
    ::ShowWindow(hwnd_, SW_HIDE);
    ::SetWindowLongPtrW(hwnd_, GWLP_USERDATA, 0);
    ::DestroyWindow(hwnd_);
  }
  hwnd_ = nullptr;
  tracking_mouse_ = false;
  has_last_mouse_ = false;
  active_index_ = -1;
  pressed_index_ = -1;
  rows_.clear();

  DiscardDeviceResources();
  icon_new_diary_.Reset();
  icon_sync_.Reset();
  icon_lock_shackle_.Reset();
  icon_settings_gear_.Reset();
  icon_quit_path_.Reset();
  icon_stroke_style_.Reset();
  ellipsis_sign_.Reset();
  text_format_.Reset();
  dwrite_factory_.Reset();
  d2d_factory_.Reset();

  ResolvePending(std::nullopt);

  if (messenger_ != nullptr) {
    moodiary_desktop::tray_menu::TrayMenuHost::SetUp(messenger_, nullptr);
    messenger_ = nullptr;
  }
}

void TrayMenu::Show(
    const flutter::EncodableList& items,
    const moodiary_desktop::tray_menu::TrayMenuPalette& palette,
    ReplyCallback result) {
  // Resolve any previously open menu cleanly before presenting the new one.
  dismiss_on_deactivate_ = false;
  if (hwnd_ != nullptr && ::GetCapture() == hwnd_) {
    ::ReleaseCapture();
  }
  ResolvePending(std::nullopt);

  if (items.empty()) {
    if (hwnd_ != nullptr && ::IsWindow(hwnd_)) {
      ::ShowWindow(hwnd_, SW_HIDE);
    }
    if (result) {
      result(std::optional<int64_t>(std::nullopt));
    }
    return;
  }

  palette_.raised = ArgbToD2D(palette.raised());
  palette_.raised.a = 1.0f;
  palette_.border = ArgbToD2D(palette.border());
  palette_.border_colorref =
      CompositeOverToColorRef(palette.border(), palette.raised());
  palette_.divider = ArgbToD2D(palette.divider());
  palette_.fill_hover = ArgbToD2D(palette.fill_hover());
  palette_.fill_pressed = ArgbToD2D(palette.fill_pressed());
  palette_.text = ArgbToD2D(palette.text());
  palette_.text_muted = ArgbToD2D(palette.text_muted());
  palette_.disabled_text = ArgbToD2D(palette.disabled_text());
  palette_.danger_subtle = ArgbToD2D(palette.danger_subtle());
  palette_.danger_subtle_pressed = ArgbToD2D(palette.danger_subtle_pressed());
  palette_.danger_text = ArgbToD2D(palette.danger_text());
  palette_.dark = palette.dark();

  rows_.clear();
  rows_.reserve(items.size());
  has_any_icon_ = false;
  for (const auto& entry : items) {
    const auto* custom = std::get_if<flutter::CustomEncodableValue>(&entry);
    if (custom == nullptr ||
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
      const std::string& icon = data.icon();
      if (icon == "show") {
        row.icon = IconKind::kShow;
      } else if (icon == "newDiary") {
        row.icon = IconKind::kNewDiary;
      } else if (icon == "sync") {
        row.icon = IconKind::kSync;
      } else if (icon == "lock") {
        row.icon = IconKind::kLock;
      } else if (icon == "settings") {
        row.icon = IconKind::kSettings;
      } else if (icon == "quit") {
        row.icon = IconKind::kQuit;
      }
      if (row.icon != IconKind::kNone) {
        has_any_icon_ = true;
      }
    }
    rows_.push_back(std::move(row));
  }

  if (rows_.empty() || !EnsureFactories() || !EnsureWindow()) {
    rows_.clear();
    if (result) {
      result(std::optional<int64_t>(std::nullopt));
    }
    return;
  }

  active_index_ = -1;
  pressed_index_ = -1;
  tracking_mouse_ = false;
  has_last_mouse_ = false;
  pending_reply_ = std::move(result);

  POINT cursor{};
  ::GetCursorPos(&cursor);
  HMONITOR monitor = ::MonitorFromPoint(cursor, MONITOR_DEFAULTTONEAREST);
  dpi_ = GetDpiForMonitorSafe(monitor);

  LayoutRows();
  ApplyWindowChrome();
  PositionAndShow(cursor);
}

std::optional<moodiary_desktop::tray_menu::FlutterError> TrayMenu::Hide() {
  Dismiss(std::nullopt);
  return std::nullopt;
}

bool TrayMenu::EnsureFactories() {
  if (!d2d_factory_) {
    const HRESULT hr = ::D2D1CreateFactory(
        D2D1_FACTORY_TYPE_SINGLE_THREADED, __uuidof(ID2D1Factory), nullptr,
        reinterpret_cast<void**>(d2d_factory_.Put()));
    if (FAILED(hr)) {
      return false;
    }
  }

  if (!dwrite_factory_) {
    const HRESULT hr = ::DWriteCreateFactory(
        DWRITE_FACTORY_TYPE_SHARED, __uuidof(IDWriteFactory),
        reinterpret_cast<IUnknown**>(dwrite_factory_.Put()));
    if (FAILED(hr)) {
      return false;
    }
  }

  if (!icon_stroke_style_) {
    const D2D1_STROKE_STYLE_PROPERTIES stroke_props =
        D2D1::StrokeStyleProperties(D2D1_CAP_STYLE_ROUND, D2D1_CAP_STYLE_ROUND,
                                    D2D1_CAP_STYLE_ROUND, D2D1_LINE_JOIN_ROUND);
    if (FAILED(d2d_factory_->CreateStrokeStyle(stroke_props, nullptr, 0,
                                               icon_stroke_style_.Put()))) {
      return false;
    }
  }

  if (!text_format_) {
    const wchar_t* font_family = L"Segoe UI";
    ComPtr<IDWriteFontCollection> system_fonts;
    if (SUCCEEDED(dwrite_factory_->GetSystemFontCollection(system_fonts.Put(),
                                                           FALSE))) {
      UINT32 family_index = 0;
      BOOL exists = FALSE;
      if (SUCCEEDED(system_fonts->FindFamilyName(
              L"Segoe UI Variable", &family_index, &exists)) &&
          exists) {
        font_family = L"Segoe UI Variable";
      }
    }

    if (FAILED(dwrite_factory_->CreateTextFormat(
            font_family, nullptr, DWRITE_FONT_WEIGHT_REGULAR,
            DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STRETCH_NORMAL, kFontSizeDip,
            L"", text_format_.Put()))) {
      return false;
    }
    text_format_->SetTextAlignment(DWRITE_TEXT_ALIGNMENT_LEADING);
    text_format_->SetParagraphAlignment(DWRITE_PARAGRAPH_ALIGNMENT_CENTER);
    text_format_->SetWordWrapping(DWRITE_WORD_WRAPPING_NO_WRAP);

    if (SUCCEEDED(dwrite_factory_->CreateEllipsisTrimmingSign(
            text_format_.Get(), ellipsis_sign_.Put()))) {
      DWRITE_TRIMMING trimming{};
      trimming.granularity = DWRITE_TRIMMING_GRANULARITY_CHARACTER;
      text_format_->SetTrimming(&trimming, ellipsis_sign_.Get());
    }
  }

  return BuildIconGeometries();
}

bool TrayMenu::BuildIconGeometries() {
  // Lucide square-pen (24x24 scaled into 16x16 DIPs).
  if (!icon_new_diary_) {
    if (FAILED(d2d_factory_->CreatePathGeometry(icon_new_diary_.Put()))) {
      return false;
    }
    ComPtr<ID2D1GeometrySink> sink;
    if (FAILED(icon_new_diary_->Open(sink.Put()))) {
      return false;
    }
    sink->BeginFigure(IconPt(12.0f, 3.0f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddLine(IconPt(5.0f, 3.0f));
    sink->AddArc(IconArc(3.0f, 5.0f, 2.0f, 2.0f, false));
    sink->AddLine(IconPt(3.0f, 19.0f));
    sink->AddArc(IconArc(5.0f, 21.0f, 2.0f, 2.0f, false));
    sink->AddLine(IconPt(19.0f, 21.0f));
    sink->AddArc(IconArc(21.0f, 19.0f, 2.0f, 2.0f, false));
    sink->AddLine(IconPt(21.0f, 12.0f));
    sink->EndFigure(D2D1_FIGURE_END_OPEN);

    sink->BeginFigure(IconPt(18.375f, 2.625f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddArc(IconArc(21.375f, 5.625f, 2.1213f, 2.1213f, true));
    sink->AddLine(IconPt(12.362f, 14.639f));
    sink->AddArc(IconArc(11.509f, 15.144f, 2.0f, 2.0f, true));
    sink->AddLine(IconPt(8.636f, 15.984f));
    sink->AddArc(IconArc(8.016f, 15.364f, 0.5f, 0.5f, true));
    sink->AddLine(IconPt(8.856f, 12.491f));
    sink->AddArc(IconArc(9.362f, 11.639f, 2.0f, 2.0f, true));
    sink->EndFigure(D2D1_FIGURE_END_CLOSED);
    if (FAILED(sink->Close())) {
      return false;
    }
  }

  // Lucide refresh-cw.
  if (!icon_sync_) {
    if (FAILED(d2d_factory_->CreatePathGeometry(icon_sync_.Put()))) {
      return false;
    }
    ComPtr<ID2D1GeometrySink> sink;
    if (FAILED(icon_sync_->Open(sink.Put()))) {
      return false;
    }
    sink->BeginFigure(IconPt(3.0f, 12.0f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddArc(IconArc(12.0f, 3.0f, 9.0f, 9.0f, true));
    sink->AddArc(IconArc(18.74f, 5.74f, 9.75f, 9.75f, true));
    sink->AddLine(IconPt(21.0f, 8.0f));
    sink->EndFigure(D2D1_FIGURE_END_OPEN);

    sink->BeginFigure(IconPt(21.0f, 3.0f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddLine(IconPt(21.0f, 8.0f));
    sink->AddLine(IconPt(16.0f, 8.0f));
    sink->EndFigure(D2D1_FIGURE_END_OPEN);

    sink->BeginFigure(IconPt(21.0f, 12.0f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddArc(IconArc(12.0f, 21.0f, 9.0f, 9.0f, true));
    sink->AddArc(IconArc(5.26f, 18.26f, 9.75f, 9.75f, true));
    sink->AddLine(IconPt(3.0f, 16.0f));
    sink->EndFigure(D2D1_FIGURE_END_OPEN);

    sink->BeginFigure(IconPt(8.0f, 16.0f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddLine(IconPt(3.0f, 16.0f));
    sink->AddLine(IconPt(3.0f, 21.0f));
    sink->EndFigure(D2D1_FIGURE_END_OPEN);
    if (FAILED(sink->Close())) {
      return false;
    }
  }

  // Lucide lock-keyhole shackle.
  if (!icon_lock_shackle_) {
    if (FAILED(d2d_factory_->CreatePathGeometry(icon_lock_shackle_.Put()))) {
      return false;
    }
    ComPtr<ID2D1GeometrySink> sink;
    if (FAILED(icon_lock_shackle_->Open(sink.Put()))) {
      return false;
    }
    sink->BeginFigure(IconPt(7.0f, 10.0f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddLine(IconPt(7.0f, 7.0f));
    sink->AddArc(IconArc(17.0f, 7.0f, 5.0f, 5.0f, true));
    sink->AddLine(IconPt(17.0f, 10.0f));
    sink->EndFigure(D2D1_FIGURE_END_OPEN);
    if (FAILED(sink->Close())) {
      return false;
    }
  }

  // Lucide settings 6-tooth gear contour.
  if (!icon_settings_gear_) {
    if (FAILED(d2d_factory_->CreatePathGeometry(icon_settings_gear_.Put()))) {
      return false;
    }
    ComPtr<ID2D1GeometrySink> sink;
    if (FAILED(icon_settings_gear_->Open(sink.Put()))) {
      return false;
    }
    constexpr float kR = 2.34f;
    sink->BeginFigure(IconPt(9.671f, 4.136f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddArc(IconArc(14.330f, 4.136f, kR, kR, true));
    sink->AddArc(IconArc(17.649f, 6.051f, kR, kR, false));
    sink->AddArc(IconArc(19.979f, 10.084f, kR, kR, true));
    sink->AddArc(IconArc(19.979f, 13.915f, kR, kR, false));
    sink->AddArc(IconArc(17.649f, 17.948f, kR, kR, true));
    sink->AddArc(IconArc(14.330f, 19.863f, kR, kR, false));
    sink->AddArc(IconArc(9.671f, 19.863f, kR, kR, true));
    sink->AddArc(IconArc(6.351f, 17.948f, kR, kR, false));
    sink->AddArc(IconArc(4.021f, 13.915f, kR, kR, true));
    sink->AddArc(IconArc(4.021f, 10.084f, kR, kR, false));
    sink->AddArc(IconArc(6.350f, 6.051f, kR, kR, true));
    sink->AddArc(IconArc(9.671f, 4.136f, kR, kR, false));
    sink->EndFigure(D2D1_FIGURE_END_CLOSED);
    if (FAILED(sink->Close())) {
      return false;
    }
  }

  // Lucide log-out door bracket & arrowhead.
  if (!icon_quit_path_) {
    if (FAILED(d2d_factory_->CreatePathGeometry(icon_quit_path_.Put()))) {
      return false;
    }
    ComPtr<ID2D1GeometrySink> sink;
    if (FAILED(icon_quit_path_->Open(sink.Put()))) {
      return false;
    }
    sink->BeginFigure(IconPt(9.0f, 21.0f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddLine(IconPt(5.0f, 21.0f));
    sink->AddArc(IconArc(3.0f, 19.0f, 2.0f, 2.0f, true));
    sink->AddLine(IconPt(3.0f, 5.0f));
    sink->AddArc(IconArc(5.0f, 3.0f, 2.0f, 2.0f, true));
    sink->AddLine(IconPt(9.0f, 3.0f));
    sink->EndFigure(D2D1_FIGURE_END_OPEN);

    sink->BeginFigure(IconPt(16.0f, 17.0f), D2D1_FIGURE_BEGIN_HOLLOW);
    sink->AddLine(IconPt(21.0f, 12.0f));
    sink->AddLine(IconPt(16.0f, 7.0f));
    sink->EndFigure(D2D1_FIGURE_END_OPEN);
    if (FAILED(sink->Close())) {
      return false;
    }
  }

  return true;
}

bool TrayMenu::EnsureWindow() {
  if (hwnd_ != nullptr && ::IsWindow(hwnd_)) {
    return true;
  }

  const HINSTANCE instance = ::GetModuleHandleW(nullptr);
  if (!g_tray_menu_class_registered) {
    WNDCLASSEXW wc{};
    wc.cbSize = sizeof(wc);
    wc.style = CS_HREDRAW | CS_VREDRAW;
    wc.lpfnWndProc = &TrayMenu::WndProc;
    wc.hInstance = instance;
    wc.hCursor = ::LoadCursorW(nullptr, IDC_ARROW);
    wc.hbrBackground = nullptr;
    wc.lpszClassName = kTrayMenuClassName;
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
  if (!d2d_factory_ || hwnd_ == nullptr || !::IsWindow(hwnd_)) {
    return false;
  }

  RECT client{};
  ::GetClientRect(hwnd_, &client);
  const UINT32 width_px = static_cast<UINT32>(
      std::max<LONG>(1, client.right - client.left));
  const UINT32 height_px = static_cast<UINT32>(
      std::max<LONG>(1, client.bottom - client.top));
  const D2D1_SIZE_U target_size = D2D1::SizeU(width_px, height_px);

  if (!render_target_) {
    // Premultiplied alpha with an opaque Clear(raised) avoids a 1px DWM glass
    // seam along DwmExtendFrameIntoClientArea's bottom shadow margin.
    const D2D1_RENDER_TARGET_PROPERTIES rt_props = D2D1::RenderTargetProperties(
        D2D1_RENDER_TARGET_TYPE_DEFAULT,
        D2D1::PixelFormat(DXGI_FORMAT_B8G8R8A8_UNORM,
                          D2D1_ALPHA_MODE_PREMULTIPLIED));
    const D2D1_HWND_RENDER_TARGET_PROPERTIES hwnd_props =
        D2D1::HwndRenderTargetProperties(hwnd_, target_size,
                                           D2D1_PRESENT_OPTIONS_NONE);
    if (FAILED(d2d_factory_->CreateHwndRenderTarget(
            rt_props, hwnd_props, render_target_.Put()))) {
      return false;
    }
    render_target_->SetAntialiasMode(D2D1_ANTIALIAS_MODE_PER_PRIMITIVE);
    render_target_->SetTextAntialiasMode(D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE);
    if (FAILED(render_target_->CreateSolidColorBrush(palette_.text,
                                                     brush_.Put()))) {
      DiscardDeviceResources();
      return false;
    }
  } else {
    const D2D1_SIZE_U current_size = render_target_->GetPixelSize();
    if (current_size.width != target_size.width ||
        current_size.height != target_size.height) {
      if (FAILED(render_target_->Resize(target_size))) {
        DiscardDeviceResources();
        return false;
      }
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
  if (hwnd_ == nullptr || !::IsWindow(hwnd_)) {
    return;
  }

  Win32Window::ApplyDarkMode(hwnd_, palette_.dark);

  const DWORD corner_pref = kDwmwcpRound;
  const HRESULT hr_corner = ::DwmSetWindowAttribute(
      hwnd_, kDwmwaWindowCornerPreference, &corner_pref, sizeof(corner_pref));

  const COLORREF border_color = palette_.border_colorref;
  const HRESULT hr_border = ::DwmSetWindowAttribute(
      hwnd_, kDwmwaBorderColor, &border_color, sizeof(border_color));

  dwm_rounded_ = SUCCEEDED(hr_corner);
  draw_fallback_border_ = FAILED(hr_corner) || FAILED(hr_border);

  if (dwm_rounded_) {
    const MARGINS margins = {0, 0, 0, 1};
    ::DwmExtendFrameIntoClientArea(hwnd_, &margins);
  }
}

void TrayMenu::LayoutRows() {
  const float icon_slot_dip =
      has_any_icon_ ? (kIconBoxDip + kIconLabelGapDip) : 0.0f;
  const float fixed_horizontal_dip =
      kOuterInsetX * 2.0f + kRowPaddingX * 2.0f + icon_slot_dip;

  float max_label_dip = 0.0f;
  for (const auto& row : rows_) {
    if (row.is_separator || row.label.empty()) {
      continue;
    }
    ComPtr<IDWriteTextLayout> measure;
    if (SUCCEEDED(dwrite_factory_->CreateTextLayout(
            row.label.c_str(), static_cast<UINT32>(row.label.size()),
            text_format_.Get(), 10000.0f, kRowHeightDip, measure.Put()))) {
      DWRITE_TEXT_METRICS metrics{};
      if (SUCCEEDED(measure->GetMetrics(&metrics))) {
        max_label_dip = std::max(max_label_dip,
                                 std::ceil(metrics.widthIncludingTrailingWhitespace));
      }
    }
  }

  const float desired_width =
      fixed_horizontal_dip + max_label_dip + kLabelMeasurePaddingDip;
  panel_width_dip_ = std::clamp(desired_width, kMinWidthDip, kMaxWidthDip);

  const float label_width_dip =
      std::max(1.0f, panel_width_dip_ - fixed_horizontal_dip);

  float y = kOuterInsetY;
  for (size_t i = 0; i < rows_.size(); ++i) {
    Row& row = rows_[i];
    if (row.is_separator) {
      row.bounds = D2D1::RectF(kDividerInsetX, y,
                               panel_width_dip_ - kDividerInsetX,
                               y + kDividerTotalHeightDip);
      row.hit_bounds = row.bounds;
      row.text_layout.Reset();
      y += kDividerTotalHeightDip;
      continue;
    }

    row.bounds = D2D1::RectF(kOuterInsetX, y, panel_width_dip_ - kOuterInsetX,
                             y + kRowHeightDip);
    const bool prev_is_item = i > 0 && !rows_[i - 1].is_separator;
    const bool next_is_item =
        (i + 1) < rows_.size() && !rows_[i + 1].is_separator;
    const float half_gap = kRowSpacingDip * 0.5f;
    row.hit_bounds = D2D1::RectF(
        row.bounds.left, row.bounds.top - (prev_is_item ? half_gap : 0.0f),
        row.bounds.right, row.bounds.bottom + (next_is_item ? half_gap : 0.0f));

    row.text_layout.Reset();
    if (!row.label.empty()) {
      dwrite_factory_->CreateTextLayout(
          row.label.c_str(), static_cast<UINT32>(row.label.size()),
          text_format_.Get(), label_width_dip, kRowHeightDip,
          row.text_layout.Put());
    }

    y += kRowHeightDip;
    if (next_is_item) {
      y += kRowSpacingDip;
    }
  }
  panel_height_dip_ = y + kOuterInsetY;
}

void TrayMenu::PositionAndShow(POINT cursor) {
  if (hwnd_ == nullptr || !::IsWindow(hwnd_)) {
    return;
  }

  HMONITOR monitor = ::MonitorFromPoint(cursor, MONITOR_DEFAULTTONEAREST);
  MONITORINFO mi{};
  mi.cbSize = sizeof(mi);
  RECT work{};
  if (monitor != nullptr && ::GetMonitorInfoW(monitor, &mi)) {
    work = mi.rcWork;
  } else {
    ::SystemParametersInfoW(SPI_GETWORKAREA, 0, &work, 0);
  }

  const float scale = static_cast<float>(dpi_) / 96.0f;
  const int width_px = static_cast<int>(std::ceil(panel_width_dip_ * scale));
  const int height_px = static_cast<int>(std::ceil(panel_height_dip_ * scale));
  const int margin_px = static_cast<int>(std::round(kScreenEdgeMarginDip * scale));

  // Prefer right of cursor unless it would overflow the work area; then flip
  // left. Prefer above cursor when near/inside a bottom taskbar.
  int x = cursor.x;
  if (x + width_px > work.right - margin_px) {
    x = cursor.x - width_px;
  }

  int y = cursor.y - height_px;
  if (y < work.top + margin_px) {
    y = cursor.y;
  }

  const int min_x = work.left + margin_px;
  const int max_x = work.right - margin_px - width_px;
  if (max_x >= min_x) {
    x = std::clamp(x, min_x, max_x);
  } else {
    x = work.left;
  }

  const int min_y = work.top + margin_px;
  const int max_y = work.bottom - margin_px - height_px;
  if (max_y >= min_y) {
    y = std::clamp(y, min_y, max_y);
  } else {
    y = work.top;
  }

  // Keep deactivation dismissal suppressed while placing and focusing the menu.
  dismiss_on_deactivate_ = false;
  ::SetWindowPos(hwnd_, HWND_TOPMOST, x, y, width_px, height_px,
                 SWP_NOACTIVATE);
  ::ShowWindow(hwnd_, SW_SHOW);
  ::SetForegroundWindow(hwnd_);
  ::SetFocus(hwnd_);
  ::InvalidateRect(hwnd_, nullptr, FALSE);
  ::UpdateWindow(hwnd_);
  dismiss_on_deactivate_ = true;
}

void TrayMenu::Render() {
  if (!EnsureRenderTarget()) {
    return;
  }

  const float scale = static_cast<float>(dpi_) / 96.0f;
  const float label_x = kOuterInsetX + kRowPaddingX +
                        (has_any_icon_ ? (kIconBoxDip + kIconLabelGapDip) : 0.0f);
  const float icon_x = kOuterInsetX + kRowPaddingX;

  render_target_->BeginDraw();
  render_target_->SetTransform(D2D1::Matrix3x2F::Identity());
  render_target_->Clear(palette_.raised);

  for (size_t i = 0; i < rows_.size(); ++i) {
    const Row& row = rows_[i];
    if (row.is_separator) {
      const float line_y =
          std::round((row.bounds.top + kDividerMarginY) * scale) / scale;
      brush_->SetColor(palette_.divider);
      render_target_->FillRectangle(
          D2D1::RectF(row.bounds.left, line_y, row.bounds.right,
                      line_y + kDividerThicknessDip),
          brush_.Get());
      continue;
    }

    const int index = static_cast<int>(i);
    const bool is_active = row.enabled && index == active_index_;
    const bool is_pressed = is_active && index == pressed_index_;

    if (is_active) {
      const D2D1_COLOR_F bg = is_pressed
                                  ? (row.hover_destructive
                                         ? palette_.danger_subtle_pressed
                                         : palette_.fill_pressed)
                                  : (row.hover_destructive
                                         ? palette_.danger_subtle
                                         : palette_.fill_hover);
      brush_->SetColor(bg);
      render_target_->FillRoundedRectangle(
          D2D1::RoundedRect(row.bounds, kRowRadiusDip, kRowRadiusDip),
          brush_.Get());
    }

    D2D1_COLOR_F label_color = palette_.text;
    D2D1_COLOR_F icon_color = palette_.text_muted;
    if (!row.enabled) {
      label_color = palette_.disabled_text;
      icon_color = palette_.disabled_text;
    } else if (is_active) {
      label_color =
          row.hover_destructive ? palette_.danger_text : palette_.text;
      icon_color = label_color;
    }

    if (row.icon != IconKind::kNone) {
      const float icon_y =
          row.bounds.top + (kRowHeightDip - kIconBoxDip) * 0.5f;
      brush_->SetColor(icon_color);
      DrawIcon(row.icon, icon_x, icon_y, brush_.Get());
    }

    if (row.text_layout) {
      brush_->SetColor(label_color);
      render_target_->DrawTextLayout(D2D1::Point2F(label_x, row.bounds.top),
                                     row.text_layout.Get(), brush_.Get(),
                                     D2D1_DRAW_TEXT_OPTIONS_CLIP);
    }
  }

  // On Windows 10 (or if DWM border fails), paint a crisp 1px interior border.
  if (draw_fallback_border_) {
    const float half_px = 0.5f / scale;
    const D2D1_RECT_F frame = D2D1::RectF(
        half_px, half_px, panel_width_dip_ - half_px, panel_height_dip_ - half_px);
    brush_->SetColor(palette_.border);
    render_target_->DrawRectangle(frame, brush_.Get(), 1.0f / scale);
  }

  const HRESULT hr = render_target_->EndDraw();
  if (hr == D2DERR_RECREATE_TARGET) {
    DiscardDeviceResources();
    if (hwnd_ != nullptr && ::IsWindow(hwnd_)) {
      ::InvalidateRect(hwnd_, nullptr, FALSE);
    }
  }
}

void TrayMenu::DrawIcon(IconKind kind, float x, float y, ID2D1Brush* brush) {
  render_target_->SetTransform(D2D1::Matrix3x2F::Translation(x, y));
  ID2D1StrokeStyle* style = icon_stroke_style_.Get();

  switch (kind) {
    case IconKind::kNone:
      break;
    case IconKind::kShow: {
      // Lucide app-window.
      render_target_->DrawRoundedRectangle(
          D2D1::RoundedRect(
              D2D1::RectF(2.0f * kIconScale, 4.0f * kIconScale,
                          22.0f * kIconScale, 20.0f * kIconScale),
              2.0f * kIconScale, 2.0f * kIconScale),
          brush, kIconStrokeWidthDip, style);
      render_target_->DrawLine(IconPt(2.0f, 8.0f), IconPt(22.0f, 8.0f), brush,
                               kIconStrokeWidthDip, style);
      render_target_->DrawLine(IconPt(6.0f, 4.0f), IconPt(6.0f, 8.0f), brush,
                               kIconStrokeWidthDip, style);
      render_target_->DrawLine(IconPt(10.0f, 4.0f), IconPt(10.0f, 8.0f), brush,
                               kIconStrokeWidthDip, style);
      break;
    }
    case IconKind::kNewDiary:
      if (icon_new_diary_) {
        render_target_->DrawGeometry(icon_new_diary_.Get(), brush,
                                     kIconStrokeWidthDip, style);
      }
      break;
    case IconKind::kSync:
      if (icon_sync_) {
        render_target_->DrawGeometry(icon_sync_.Get(), brush,
                                     kIconStrokeWidthDip, style);
      }
      break;
    case IconKind::kLock: {
      // Lucide lock-keyhole.
      render_target_->DrawRoundedRectangle(
          D2D1::RoundedRect(
              D2D1::RectF(3.0f * kIconScale, 10.0f * kIconScale,
                          21.0f * kIconScale, 22.0f * kIconScale),
              2.0f * kIconScale, 2.0f * kIconScale),
          brush, kIconStrokeWidthDip, style);
      if (icon_lock_shackle_) {
        render_target_->DrawGeometry(icon_lock_shackle_.Get(), brush,
                                     kIconStrokeWidthDip, style);
      }
      render_target_->DrawEllipse(
          D2D1::Ellipse(IconPt(12.0f, 16.0f), 1.0f * kIconScale,
                        1.0f * kIconScale),
          brush, kIconStrokeWidthDip, style);
      break;
    }
    case IconKind::kSettings: {
      // Lucide settings.
      if (icon_settings_gear_) {
        render_target_->DrawGeometry(icon_settings_gear_.Get(), brush,
                                     kIconStrokeWidthDip, style);
      }
      render_target_->DrawEllipse(
          D2D1::Ellipse(IconPt(12.0f, 12.0f), 3.0f * kIconScale,
                        3.0f * kIconScale),
          brush, kIconStrokeWidthDip, style);
      break;
    }
    case IconKind::kQuit: {
      // Lucide log-out.
      if (icon_quit_path_) {
        render_target_->DrawGeometry(icon_quit_path_.Get(), brush,
                                     kIconStrokeWidthDip, style);
      }
      render_target_->DrawLine(IconPt(9.0f, 12.0f), IconPt(21.0f, 12.0f), brush,
                               kIconStrokeWidthDip, style);
      break;
    }
  }

  render_target_->SetTransform(D2D1::Matrix3x2F::Identity());
}

int TrayMenu::HitTest(float dip_x, float dip_y) const {
  for (size_t i = 0; i < rows_.size(); ++i) {
    const Row& row = rows_[i];
    if (row.is_separator || !row.enabled) {
      continue;
    }
    if (dip_x >= row.hit_bounds.left && dip_x <= row.hit_bounds.right &&
        dip_y >= row.hit_bounds.top && dip_y <= row.hit_bounds.bottom) {
      return static_cast<int>(i);
    }
  }
  return -1;
}

bool TrayMenu::IsSelectable(int index) const {
  if (index < 0 || static_cast<size_t>(index) >= rows_.size()) {
    return false;
  }
  const Row& row = rows_[static_cast<size_t>(index)];
  return !row.is_separator && row.enabled;
}

void TrayMenu::MoveSelection(int delta) {
  if (rows_.empty()) {
    return;
  }
  const int count = static_cast<int>(rows_.size());
  int cursor = active_index_;
  if (cursor < 0) {
    cursor = delta > 0 ? -1 : count;
  }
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

void TrayMenu::SelectBoundary(bool first) {
  if (rows_.empty()) {
    return;
  }
  const int count = static_cast<int>(rows_.size());
  const int start = first ? 0 : count - 1;
  const int step = first ? 1 : -1;
  for (int i = start; i >= 0 && i < count; i += step) {
    if (IsSelectable(i)) {
      if (active_index_ != i || pressed_index_ != -1) {
        active_index_ = i;
        pressed_index_ = -1;
        ::InvalidateRect(hwnd_, nullptr, FALSE);
      }
      return;
    }
  }
}

void TrayMenu::Dismiss(std::optional<int64_t> selected_id) {
  dismiss_on_deactivate_ = false;
  if (hwnd_ != nullptr && ::GetCapture() == hwnd_) {
    ::ReleaseCapture();
  }
  if (hwnd_ != nullptr && ::IsWindow(hwnd_)) {
    ::ShowWindow(hwnd_, SW_HIDE);
  }
  tracking_mouse_ = false;
  has_last_mouse_ = false;
  active_index_ = -1;
  pressed_index_ = -1;
  ResolvePending(selected_id);
}

void TrayMenu::ResolvePending(std::optional<int64_t> selected_id) {
  if (!pending_reply_) {
    return;
  }
  ReplyCallback reply = std::move(pending_reply_);
  pending_reply_ = nullptr;
  reply(selected_id);
}

// static
LRESULT CALLBACK TrayMenu::WndProc(HWND hwnd,
                                   UINT message,
                                   WPARAM wparam,
                                   LPARAM lparam) noexcept {
  if (message == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    ::SetWindowLongPtrW(hwnd, GWLP_USERDATA,
                        reinterpret_cast<LONG_PTR>(cs->lpCreateParams));
    return ::DefWindowProcW(hwnd, message, wparam, lparam);
  }

  auto* self =
      reinterpret_cast<TrayMenu*>(::GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  if (self != nullptr) {
    return self->HandleMessage(hwnd, message, wparam, lparam);
  }
  return ::DefWindowProcW(hwnd, message, wparam, lparam);
}

LRESULT TrayMenu::HandleMessage(HWND hwnd,
                                UINT message,
                                WPARAM wparam,
                                LPARAM lparam) noexcept {
  switch (message) {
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
        TRACKMOUSEEVENT tme{};
        tme.cbSize = sizeof(tme);
        tme.dwFlags = TME_LEAVE;
        tme.hwndTrack = hwnd;
        if (::TrackMouseEvent(&tme)) {
          tracking_mouse_ = true;
        }
      }
      const POINT pt = {GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      if (has_last_mouse_ && pt.x == last_mouse_.x && pt.y == last_mouse_.y) {
        return 0;
      }
      has_last_mouse_ = true;
      last_mouse_ = pt;

      const float inv_scale = 96.0f / static_cast<float>(dpi_);
      const int hit = HitTest(static_cast<float>(pt.x) * inv_scale,
                              static_cast<float>(pt.y) * inv_scale);
      const int next_active =
          (pressed_index_ != -1) ? (hit == pressed_index_ ? pressed_index_ : -1)
                                 : hit;
      if (next_active != active_index_) {
        active_index_ = next_active;
        ::InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;
    }

    case WM_MOUSELEAVE:
      tracking_mouse_ = false;
      has_last_mouse_ = false;
      if (active_index_ != -1) {
        active_index_ = -1;
        ::InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;

    case WM_LBUTTONDOWN: {
      const float inv_scale = 96.0f / static_cast<float>(dpi_);
      const int hit =
          HitTest(static_cast<float>(GET_X_LPARAM(lparam)) * inv_scale,
                  static_cast<float>(GET_Y_LPARAM(lparam)) * inv_scale);
      if (hit != -1) {
        pressed_index_ = hit;
        active_index_ = hit;
        ::SetCapture(hwnd);
        ::InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;
    }

    case WM_LBUTTONUP: {
      const int pressed = pressed_index_;
      pressed_index_ = -1;
      if (::GetCapture() == hwnd) {
        ::ReleaseCapture();
      }
      const float inv_scale = 96.0f / static_cast<float>(dpi_);
      const int hit =
          HitTest(static_cast<float>(GET_X_LPARAM(lparam)) * inv_scale,
                  static_cast<float>(GET_Y_LPARAM(lparam)) * inv_scale);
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
      switch (wparam) {
        case VK_ESCAPE:
          Dismiss(std::nullopt);
          return 0;
        case VK_RETURN:
        case VK_SPACE:
          if (IsSelectable(active_index_)) {
            Dismiss(rows_[static_cast<size_t>(active_index_)].id);
          }
          return 0;
        case VK_DOWN:
          MoveSelection(1);
          return 0;
        case VK_UP:
          MoveSelection(-1);
          return 0;
        case VK_HOME:
          SelectBoundary(true);
          return 0;
        case VK_END:
          SelectBoundary(false);
          return 0;
        default:
          break;
      }
      return 0;

    case WM_ACTIVATE:
      if (LOWORD(wparam) == WA_INACTIVE && dismiss_on_deactivate_) {
        Dismiss(std::nullopt);
      }
      return 0;

    case WM_CANCELMODE:
    case WM_DISPLAYCHANGE:
      if (dismiss_on_deactivate_) {
        Dismiss(std::nullopt);
      }
      return 0;

    case WM_DPICHANGED: {
      const UINT new_dpi = HIWORD(wparam);
      if (new_dpi > 0 && new_dpi != dpi_) {
        dpi_ = new_dpi;
        const float scale = static_cast<float>(dpi_) / 96.0f;
        const int width_px =
            static_cast<int>(std::ceil(panel_width_dip_ * scale));
        const int height_px =
            static_cast<int>(std::ceil(panel_height_dip_ * scale));
        const auto* suggested = reinterpret_cast<const RECT*>(lparam);
        const int x = suggested != nullptr ? suggested->left : 0;
        const int y = suggested != nullptr ? suggested->top : 0;
        ::SetWindowPos(hwnd, nullptr, x, y, width_px, height_px,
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
        tracking_mouse_ = false;
        has_last_mouse_ = false;
        active_index_ = -1;
        pressed_index_ = -1;
        DiscardDeviceResources();
        ResolvePending(std::nullopt);
      }
      return 0;

    default:
      break;
  }

  return ::DefWindowProcW(hwnd, message, wparam, lparam);
}
