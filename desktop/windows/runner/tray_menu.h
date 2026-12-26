#ifndef RUNNER_TRAY_MENU_H_
#define RUNNER_TRAY_MENU_H_

#include <d2d1.h>
#include <dwrite.h>
#include <windows.h>

#include <flutter/binary_messenger.h>

#include <cstdint>
#include <functional>
#include <optional>
#include <string>
#include <vector>

#include "tray_menu.g.h"

// Native Win32 + Direct2D/DirectWrite + DWM mui-styled system tray context menu.
class TrayMenu final : public moodiary_desktop::tray_menu::TrayMenuHost {
 public:
  TrayMenu();
  ~TrayMenu() override;

  TrayMenu(const TrayMenu&) = delete;
  TrayMenu& operator=(const TrayMenu&) = delete;

  void Attach(flutter::BinaryMessenger* messenger);
  void Detach();

  // moodiary_desktop::tray_menu::TrayMenuHost:
  void Show(const flutter::EncodableList& items,
            const moodiary_desktop::tray_menu::TrayMenuPalette& palette,
            std::function<void(
                moodiary_desktop::tray_menu::ErrorOr<std::optional<int64_t>>
                    reply)> result) override;
  std::optional<moodiary_desktop::tray_menu::FlutterError> Hide() override;

 private:
  template <typename T>
  class ComPtr {
   public:
    ComPtr() = default;
    ~ComPtr() { Reset(); }

    ComPtr(const ComPtr&) = delete;
    ComPtr& operator=(const ComPtr&) = delete;

    ComPtr(ComPtr&& other) noexcept : ptr_(other.ptr_) {
      other.ptr_ = nullptr;
    }
    ComPtr& operator=(ComPtr&& other) noexcept {
      if (this != &other) {
        Reset();
        ptr_ = other.ptr_;
        other.ptr_ = nullptr;
      }
      return *this;
    }

    T* Get() const { return ptr_; }
    T* operator->() const { return ptr_; }
    explicit operator bool() const { return ptr_ != nullptr; }

    T** Put() {
      Reset();
      return &ptr_;
    }

    void Reset(T* ptr = nullptr) {
      if (ptr_ != nullptr) {
        ptr_->Release();
      }
      ptr_ = ptr;
    }

   private:
    T* ptr_ = nullptr;
  };

  enum class IconKind {
    kNone,
    kShow,
    kNewDiary,
    kSync,
    kLock,
    kSettings,
    kQuit,
  };

  struct Row {
    int64_t id = -1;
    bool is_separator = false;
    std::wstring label;
    IconKind icon = IconKind::kNone;
    bool enabled = false;
    bool hover_destructive = false;
    D2D1_RECT_F bounds = {};
    D2D1_RECT_F hit_bounds = {};
    ComPtr<IDWriteTextLayout> text_layout;
  };

  struct Palette {
    D2D1_COLOR_F raised = {};
    D2D1_COLOR_F border = {};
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

  static LRESULT CALLBACK WndProc(HWND hwnd,
                                  UINT message,
                                  WPARAM wparam,
                                  LPARAM lparam) noexcept;
  LRESULT HandleMessage(HWND hwnd,
                        UINT message,
                        WPARAM wparam,
                        LPARAM lparam) noexcept;

  bool EnsureFactories();
  bool BuildIconGeometries();
  bool EnsureWindow();
  bool EnsureRenderTarget();
  void DiscardDeviceResources();
  void ApplyWindowChrome();

  void LayoutRows();
  void PositionAndShow(POINT cursor);
  void Render();
  void DrawIcon(IconKind kind, float x, float y, ID2D1Brush* brush);

  int HitTest(float dip_x, float dip_y) const;
  bool IsSelectable(int index) const;
  void MoveSelection(int delta);
  void SelectBoundary(bool first);
  void Dismiss(std::optional<int64_t> selected_id);
  void ResolvePending(std::optional<int64_t> selected_id);

  flutter::BinaryMessenger* messenger_ = nullptr;
  HWND hwnd_ = nullptr;
  UINT dpi_ = 96;
  bool dwm_rounded_ = false;
  bool draw_fallback_border_ = true;
  bool dismiss_on_deactivate_ = false;
  bool tracking_mouse_ = false;
  bool has_last_mouse_ = false;
  POINT last_mouse_ = {};

  Palette palette_;
  std::vector<Row> rows_;
  bool has_any_icon_ = false;
  float panel_width_dip_ = 184.0f;
  float panel_height_dip_ = 0.0f;
  int active_index_ = -1;
  int pressed_index_ = -1;

  ReplyCallback pending_reply_;

  // Device-independent Direct2D / DirectWrite resources.
  ComPtr<ID2D1Factory> d2d_factory_;
  ComPtr<IDWriteFactory> dwrite_factory_;
  ComPtr<IDWriteTextFormat> text_format_;
  ComPtr<IDWriteInlineObject> ellipsis_sign_;
  ComPtr<ID2D1StrokeStyle> icon_stroke_style_;
  ComPtr<ID2D1PathGeometry> icon_new_diary_;
  ComPtr<ID2D1PathGeometry> icon_sync_;
  ComPtr<ID2D1PathGeometry> icon_lock_shackle_;
  ComPtr<ID2D1PathGeometry> icon_settings_gear_;
  ComPtr<ID2D1PathGeometry> icon_quit_path_;

  // Device-dependent Direct2D resources.
  ComPtr<ID2D1HwndRenderTarget> render_target_;
  ComPtr<ID2D1SolidColorBrush> brush_;
};

#endif  // RUNNER_TRAY_MENU_H_
