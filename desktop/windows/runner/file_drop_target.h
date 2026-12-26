#ifndef RUNNER_FILE_DROP_TARGET_H_
#define RUNNER_FILE_DROP_TARGET_H_

#include <windows.h>
#include <ole2.h>
#include <shobjidl.h>

#include <functional>
#include <string>
#include <vector>

struct FileDropCallbacks {
  std::function<void(double, double, const std::vector<std::string>&)> on_enter;
  std::function<void(double, double, const std::vector<std::string>&)>
      on_update;
  std::function<void()> on_exit;
  std::function<void(double, double, const std::vector<std::string>&)> on_drop;
};

// COM IDropTarget bridging OS CF_HDROP file drags to Flutter in logical DIPs.
class FileDropTarget final : public IDropTarget {
 public:
  FileDropTarget(HWND window_hwnd,
                 HWND content_hwnd,
                 FileDropCallbacks callbacks);

  // Stops delivering callbacks before RevokeDragDrop and Release.
  void Detach();

  // IUnknown
  HRESULT STDMETHODCALLTYPE QueryInterface(REFIID riid,
                                           void** object) override;
  ULONG STDMETHODCALLTYPE AddRef() override;
  ULONG STDMETHODCALLTYPE Release() override;

  // IDropTarget
  HRESULT STDMETHODCALLTYPE DragEnter(IDataObject* data_object,
                                      DWORD key_state,
                                      POINTL pt,
                                      DWORD* effect) override;
  HRESULT STDMETHODCALLTYPE DragOver(DWORD key_state,
                                     POINTL pt,
                                     DWORD* effect) override;
  HRESULT STDMETHODCALLTYPE DragLeave() override;
  HRESULT STDMETHODCALLTYPE Drop(IDataObject* data_object,
                                 DWORD key_state,
                                 POINTL pt,
                                 DWORD* effect) override;

 private:
  ~FileDropTarget();

  static std::vector<std::string> ExtractFilePaths(IDataObject* data_object);
  static DWORD ChooseEffect(DWORD allowed_effects);
  void ToLogicalPoint(POINTL screen_pt, double* x, double* y) const;

  LONG ref_count_ = 1;
  HWND window_hwnd_ = nullptr;
  HWND content_hwnd_ = nullptr;
  bool detached_ = false;
  FileDropCallbacks callbacks_;
  std::vector<std::string> active_paths_;
  bool has_last_pt_ = false;
  POINTL last_pt_{0, 0};
  IDropTargetHelper* helper_ = nullptr;
  bool helper_active_ = false;
};

#endif  // RUNNER_FILE_DROP_TARGET_H_
