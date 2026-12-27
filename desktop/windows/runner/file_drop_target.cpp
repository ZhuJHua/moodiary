#include "file_drop_target.h"

#include <shellapi.h>
#include <shlobj.h>

#include <utility>

#include "utils.h"

FileDropTarget::FileDropTarget(HWND window_hwnd,
                               HWND content_hwnd,
                               FileDropHandler handler)
    : window_hwnd_(window_hwnd),
      content_hwnd_(content_hwnd),
      handler_(std::move(handler)) {
  ::CoCreateInstance(CLSID_DragDropHelper, nullptr, CLSCTX_INPROC_SERVER,
                     IID_PPV_ARGS(&helper_));
}

HRESULT STDMETHODCALLTYPE FileDropTarget::QueryInterface(REFIID riid,
                                                         void** object) {
  if (!object) return E_POINTER;
  if (riid == IID_IUnknown || riid == IID_IDropTarget) {
    *object = static_cast<IDropTarget*>(this);
    AddRef();
    return S_OK;
  }
  *object = nullptr;
  return E_NOINTERFACE;
}

ULONG STDMETHODCALLTYPE FileDropTarget::AddRef() {
  return static_cast<ULONG>(::InterlockedIncrement(&ref_count_));
}

ULONG STDMETHODCALLTYPE FileDropTarget::Release() {
  const LONG remaining = ::InterlockedDecrement(&ref_count_);
  if (remaining == 0) delete this;
  return static_cast<ULONG>(remaining);
}

std::vector<std::string> FileDropTarget::ExtractFilePaths(
    IDataObject* data_object) {
  std::vector<std::string> paths;
  FORMATETC format = {CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
  STGMEDIUM medium{};
  if (FAILED(data_object->GetData(&format, &medium))) return paths;

  if (medium.tymed == TYMED_HGLOBAL && medium.hGlobal) {
    if (auto drop = static_cast<HDROP>(::GlobalLock(medium.hGlobal))) {
      const UINT count = ::DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
      paths.reserve(count);
      for (UINT i = 0; i < count; ++i) {
        const UINT len = ::DragQueryFileW(drop, i, nullptr, 0);
        if (len == 0) continue;
        std::wstring utf16(static_cast<size_t>(len) + 1, L'\0');
        utf16.resize(::DragQueryFileW(drop, i, utf16.data(), len + 1));
        if (std::string utf8 = Utf8FromUtf16(utf16.c_str()); !utf8.empty()) {
          paths.push_back(std::move(utf8));
        }
      }
      ::GlobalUnlock(medium.hGlobal);
    }
  }
  ::ReleaseStgMedium(&medium);
  return paths;
}

DWORD FileDropTarget::ChooseEffect(DWORD allowed) {
  // Never advertise DROPEFFECT_MOVE: Moodiary copies/imports dropped files.
  if (allowed & DROPEFFECT_COPY) return DROPEFFECT_COPY;
  if (allowed & DROPEFFECT_LINK) return DROPEFFECT_LINK;
  return DROPEFFECT_NONE;
}

void FileDropTarget::Notify(FileDropPhase phase,
                            POINTL screen_pt,
                            const std::vector<std::string>& paths) const {
  POINT client{screen_pt.x, screen_pt.y};
  ::ScreenToClient(content_hwnd_, &client);
  const double scale = ::GetDpiForWindow(content_hwnd_) / 96.0;
  handler_(phase, client.x / scale, client.y / scale, paths);
}

HRESULT STDMETHODCALLTYPE FileDropTarget::DragEnter(IDataObject* data_object,
                                                    DWORD,
                                                    POINTL pt,
                                                    DWORD* effect) {
  active_paths_ = ExtractFilePaths(data_object);
  *effect = active_paths_.empty() ? DROPEFFECT_NONE : ChooseEffect(*effect);
  if (helper_) {
    POINT helper_pt{pt.x, pt.y};
    helper_->DragEnter(window_hwnd_, data_object, &helper_pt, *effect);
  }

  if (*effect == DROPEFFECT_NONE) {
    active_paths_.clear();
  } else {
    last_pt_ = pt;
    Notify(FileDropPhase::kEnter, pt, active_paths_);
  }
  return S_OK;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::DragOver(DWORD,
                                                   POINTL pt,
                                                   DWORD* effect) {
  *effect = active_paths_.empty() ? DROPEFFECT_NONE : ChooseEffect(*effect);
  if (helper_) {
    POINT helper_pt{pt.x, pt.y};
    helper_->DragOver(&helper_pt, *effect);
  }
  // OLE fires DragOver repeatedly even when stationary; skip redundant points.
  if (*effect != DROPEFFECT_NONE &&
      (pt.x != last_pt_.x || pt.y != last_pt_.y)) {
    last_pt_ = pt;
    Notify(FileDropPhase::kUpdate, pt, active_paths_);
  }
  return S_OK;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::DragLeave() {
  if (helper_) helper_->DragLeave();
  if (!active_paths_.empty()) Notify(FileDropPhase::kExit, last_pt_, {});
  active_paths_.clear();
  return S_OK;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::Drop(IDataObject* data_object,
                                               DWORD,
                                               POINTL pt,
                                               DWORD* effect) {
  active_paths_.clear();
  const auto paths = ExtractFilePaths(data_object);
  *effect = paths.empty() ? DROPEFFECT_NONE : ChooseEffect(*effect);
  if (helper_) {
    POINT helper_pt{pt.x, pt.y};
    helper_->Drop(data_object, &helper_pt, *effect);
  }
  Notify(*effect == DROPEFFECT_NONE ? FileDropPhase::kExit
                                    : FileDropPhase::kDrop,
         pt, paths);
  return S_OK;
}
