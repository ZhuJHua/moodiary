#ifndef RUNNER_TRAY_MENU_H_
#define RUNNER_TRAY_MENU_H_

#include <d2d1.h>
#include <dwrite.h>
#include <windows.h>
#include <wrl/client.h>

#include <flutter/binary_messenger.h>

#include <array>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "tray_menu.g.h"

class TrayMenu final : public moodiary_desktop::tray_menu::TrayMenuHost {
 public:
  TrayMenu();
  ~TrayMenu() override;

  TrayMenu(const TrayMenu&) = delete;
  TrayMenu& operator=(const TrayMenu&) = delete;

  void Attach(flutter::BinaryMessenger* messenger);
  void Detach();

  void Show(const flutter::EncodableList& items,
            const moodiary_desktop::tray_menu::TrayMenuPalette& palette,
            std::function<void(
                moodiary_desktop::tray_menu::ErrorOr<std::optional<int64_t>>
                    reply)> result) override;
  std::optional<moodiary_desktop::tray_menu::FlutterError> Hide() override;

 private:
  template <typename T>
  using ComPtr = Microsoft::WRL::ComPtr<T>;

  static constexpr size_t kIconCount = 6;

  struct Row {
    int64_t id = -1;
    bool is_separator = false;
    std::wstring label;
    int icon = -1;  // Index into icons_, or -1 for none.
    bool enabled = false;
    bool hover_destructive = false;
    float top_pad_dip = 0.0f;
    float bottom_pad_dip = 0.0f;
    float height_dip = 0.0f;
    ComPtr<IDWriteTextLayout> text_layout;
  };

  struct Palette {
    D2D1_COLOR_F raised = {};
    COLORREF raised_colorref = RGB(255, 255, 255);
    COLORREF border_colorref = RGB(0, 0, 0);
    D2D1_COLOR_F divider = {};
    D2D1_COLOR_F fill_hover = {};
    D2D1_COLOR_F fill_pressed = {};
    D2D1_COLOR_F text = {};
    D2D1_COLOR_F text_muted = {};
    D2D1_COLOR_F disabled_text = {};
    D2D1_COLOR_F danger_subtle = {};
    D2D1_COLOR_F danger_subtle_pressed = {};
    D2D1_COLOR_F danger_text = {};
    bool dark = false;
  };

  using ReplyCallback = std::function<void(
      moodiary_desktop::tray_menu::ErrorOr<std::optional<int64_t>> reply)>;

  static LRESULT CALLBACK OwnerWndProc(HWND hwnd,
                                       UINT message,
                                       WPARAM wparam,
                                       LPARAM lparam) noexcept;
  static LRESULT CALLBACK CallWndHookProc(int code,
                                          WPARAM wparam,
                                          LPARAM lparam) noexcept;
  static LRESULT CALLBACK MenuWndProc(HWND hwnd,
                                      UINT message,
                                      WPARAM wparam,
                                      LPARAM lparam) noexcept;

  LRESULT HandleOwnerMessage(HWND hwnd,
                             UINT message,
                             WPARAM wparam,
                             LPARAM lparam) noexcept;

  bool EnsureFactories();
  bool EnsureOwnerWindow();
  bool EnsureRenderTarget();
  void DiscardDeviceResources();
  void DestroyBrushes();
  void LayoutRows();
  void RunMenuLoop(uint64_t generation);
  void HandleMeasureItem(MEASUREITEMSTRUCT& mis) const;
  void HandleDrawItem(const DRAWITEMSTRUCT& dis);
  void HookMenuWindow(HWND menu_hwnd);
  void UnhookMenuWindow();
  void PaintMenuNonClient(HWND menu_hwnd, HDC target_dc) const;
  void ResolvePending(std::optional<int64_t> selected_id);

  std::shared_ptr<bool> alive_ = std::make_shared<bool>(true);
  flutter::BinaryMessenger* messenger_ = nullptr;
  HWND hwnd_ = nullptr;
  UINT dpi_ = 96;
  bool in_menu_loop_ = false;
  bool destroy_after_loop_ = false;
  bool draw_fallback_border_ = true;
  uint64_t generation_ = 0;
  POINT pending_cursor_ = {};

  HBRUSH bg_brush_ = nullptr;
  HBRUSH border_brush_ = nullptr;
  HWND hooked_menu_hwnd_ = nullptr;
  WNDPROC orig_menu_proc_ = nullptr;

  Palette palette_;
  std::vector<Row> rows_;
  bool has_any_icon_ = false;
  float panel_width_dip_ = 184.0f;
  float panel_height_dip_ = 0.0f;
  ReplyCallback pending_reply_;

  ComPtr<ID2D1Factory> d2d_factory_;
  ComPtr<IDWriteFactory> dwrite_factory_;
  ComPtr<IDWriteTextFormat> text_format_;
  ComPtr<IDWriteInlineObject> ellipsis_sign_;
  ComPtr<ID2D1StrokeStyle> icon_stroke_style_;
  std::array<ComPtr<ID2D1PathGeometry>, kIconCount> icons_;

  ComPtr<ID2D1DCRenderTarget> render_target_;
  ComPtr<ID2D1SolidColorBrush> brush_;
};

#endif  // RUNNER_TRAY_MENU_H_
