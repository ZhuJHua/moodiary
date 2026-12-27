#ifndef RUNNER_FILE_DROP_TARGET_H_
#define RUNNER_FILE_DROP_TARGET_H_

#include <windows.h>
#include <ole2.h>
#include <shobjidl.h>
#include <wrl/client.h>

#include <functional>
#include <string>
#include <vector>

enum class FileDropPhase { kEnter, kUpdate, kExit, kDrop };

using FileDropHandler =
    std::function<void(FileDropPhase phase,
                       double x,
                       double y,
                       const std::vector<std::string>& paths)>;

// COM IDropTarget bridging CF_HDROP file drags to Flutter in logical DIPs.
class FileDropTarget final : public IDropTarget {
 public:
  FileDropTarget(HWND window_hwnd,
                 HWND content_hwnd,
                 FileDropHandler handler);

  HRESULT STDMETHODCALLTYPE QueryInterface(REFIID riid, void** object) override;
  ULONG STDMETHODCALLTYPE AddRef() override;
  ULONG STDMETHODCALLTYPE Release() override;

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
  ~FileDropTarget() = default;

  static std::vector<std::string> ExtractFilePaths(IDataObject* data_object);
  static DWORD ChooseEffect(DWORD allowed_effects);
  void Notify(FileDropPhase phase,
              POINTL screen_pt,
              const std::vector<std::string>& paths) const;

  LONG ref_count_ = 1;
  HWND window_hwnd_;
  HWND content_hwnd_;
  FileDropHandler handler_;
  std::vector<std::string> active_paths_;
  POINTL last_pt_{0, 0};
  Microsoft::WRL::ComPtr<IDropTargetHelper> helper_;
};

#endif  // RUNNER_FILE_DROP_TARGET_H_
