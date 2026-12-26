#include "file_drop_target.h"

#include <shellapi.h>
#include <shlobj.h>

#include "utils.h"

FileDropTarget::FileDropTarget(HWND window_hwnd,
                               HWND content_hwnd,
                               FileDropCallbacks callbacks)
    : window_hwnd_(window_hwnd),
      content_hwnd_(content_hwnd),
      callbacks_(std::move(callbacks)) {
  ::CoCreateInstance(CLSID_DragDropHelper, nullptr, CLSCTX_INPROC_SERVER,
                     IID_PPV_ARGS(&helper_));
}

FileDropTarget::~FileDropTarget() {
  if (helper_) helper_->Release();
}

void FileDropTarget::Detach() {
  detached_ = true;
  callbacks_ = {};
  active_paths_.clear();
  has_last_pt_ = false;
  if (helper_ && helper_active_) helper_->DragLeave();
  helper_active_ = false;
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
  if (!data_object) return paths;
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

std::pair<double, double> FileDropTarget::ToLogicalPoint(
    POINTL screen_pt) const {
  HWND target =
      (content_hwnd_ && ::IsWindow(content_hwnd_)) ? content_hwnd_ : window_hwnd_;
  POINT client{screen_pt.x, screen_pt.y};
  double scale = 1.0;
  if (target && ::IsWindow(target)) {
    ::ScreenToClient(target, &client);
    if (const UINT dpi = ::GetDpiForWindow(target); dpi > 0) {
      scale = static_cast<double>(dpi) / 96.0;
    }
  }
  return {static_cast<double>(client.x) / scale,
          static_cast<double>(client.y) / scale};
}

HRESULT STDMETHODCALLTYPE FileDropTarget::DragEnter(IDataObject* data_object,
                                                    DWORD,
                                                    POINTL pt,
                                                    DWORD* effect) {
  if (!effect) return E_INVALIDARG;
  active_paths_.clear();
  has_last_pt_ = false;
  helper_active_ = false;
  if (detached_) {
    *effect = DROPEFFECT_NONE;
    return S_OK;
  }

  active_paths_ = ExtractFilePaths(data_object);
  const DWORD chosen =
      active_paths_.empty() ? DROPEFFECT_NONE : ChooseEffect(*effect);
  *effect = chosen;

  if (helper_) {
    POINT helper_pt{pt.x, pt.y};
    helper_active_ = SUCCEEDED(
        helper_->DragEnter(window_hwnd_, data_object, &helper_pt, chosen));
  }

  if (chosen != DROPEFFECT_NONE) {
    const auto [x, y] = ToLogicalPoint(pt);
    last_pt_ = pt;
    has_last_pt_ = true;
    if (callbacks_.on_enter) callbacks_.on_enter(x, y, active_paths_);
  } else {
    active_paths_.clear();
  }
  return S_OK;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::DragOver(DWORD,
                                                   POINTL pt,
                                                   DWORD* effect) {
  if (!effect) return E_INVALIDARG;
  if (detached_ || active_paths_.empty()) {
    *effect = DROPEFFECT_NONE;
    return S_OK;
  }

  const DWORD chosen = ChooseEffect(*effect);
  *effect = chosen;
  if (helper_ && helper_active_) {
    POINT helper_pt{pt.x, pt.y};
    helper_->DragOver(&helper_pt, chosen);
  }
  if (chosen == DROPEFFECT_NONE) return S_OK;

  // OLE fires DragOver repeatedly even when stationary; skip redundant points.
  if (!has_last_pt_ || pt.x != last_pt_.x || pt.y != last_pt_.y) {
    last_pt_ = pt;
    has_last_pt_ = true;
    const auto [x, y] = ToLogicalPoint(pt);
    if (callbacks_.on_update) callbacks_.on_update(x, y, active_paths_);
  }
  return S_OK;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::DragLeave() {
  if (helper_ && helper_active_) helper_->DragLeave();
  helper_active_ = false;
  has_last_pt_ = false;
  const bool had_drag = !active_paths_.empty();
  active_paths_.clear();
  if (!detached_ && had_drag && callbacks_.on_exit) callbacks_.on_exit();
  return S_OK;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::Drop(IDataObject* data_object,
                                               DWORD,
                                               POINTL pt,
                                               DWORD* effect) {
  if (!effect) return E_INVALIDARG;
  const bool was_helper_active = helper_active_;
  helper_active_ = false;
  has_last_pt_ = false;
  active_paths_.clear();
  if (detached_) {
    *effect = DROPEFFECT_NONE;
    return S_OK;
  }

  auto paths = ExtractFilePaths(data_object);
  const DWORD chosen = paths.empty() ? DROPEFFECT_NONE : ChooseEffect(*effect);
  *effect = chosen;
  if (helper_ && was_helper_active) {
    POINT helper_pt{pt.x, pt.y};
    helper_->Drop(data_object, &helper_pt, chosen);
  }

  if (chosen == DROPEFFECT_NONE || paths.empty()) {
    if (callbacks_.on_exit) callbacks_.on_exit();
    return S_OK;
  }
  const auto [x, y] = ToLogicalPoint(pt);
  if (callbacks_.on_drop) callbacks_.on_drop(x, y, paths);
  return S_OK;
}
