#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "win32_window.h"
#include "window_events.g.h"

// A window that hosts the main Flutter view.
class FlutterWindow : public Win32Window, public moodiary::WindowHost,
                      public moodiary::WindowsExportHost {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  moodiary::ErrorOr<int64_t> Handle() override;

  moodiary::ErrorOr<bool> PublishExport(
      const std::string& staged, const std::string& destination) override;

  std::optional<moodiary::FlutterError> CommitExport(
      const std::string& staged, const std::string& destination) override;

  void FlushForSessionEnd(HWND hwnd);

  // The project to run.
  flutter::DartProject project_;

  std::unique_ptr<moodiary::WindowEvents> window_events_;
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  bool ole_initialized_ = false;
  bool drop_registered_ = false;
  bool session_flushing_ = false;
  bool session_flushed_ = false;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
