#include "file_drop_target.h"

#include <shellapi.h>
#include <shlobj.h>

#include <utility>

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
  if (helper_) {
    helper_->Release();
    helper_ = nullptr;
  }
}

void FileDropTarget::Detach() {
  detached_ = true;
  callbacks_ = {};
  active_paths_.clear();
  has_last_pt_ = false;
  if (helper_ && helper_active_) {
    helper_->DragLeave();
  }
  helper_active_ = false;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::QueryInterface(REFIID riid,
                                                         void** object) {
  if (!object) {
    return E_POINTER;
  }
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
  if (remaining == 0) {
    delete this;
  }
  return static_cast<ULONG>(remaining);
}

// static
std::vector<std::string> FileDropTarget::ExtractFilePaths(
    IDataObject* data_object) {
  std::vector<std::string> paths;
  if (!data_object) {
    return paths;
  }
  FORMATETC format = {CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
  STGMEDIUM medium{};
  if (FAILED(data_object->GetData(&format, &medium))) {
    return paths;
  }
  if (medium.tymed == TYMED_HGLOBAL && medium.hGlobal != nullptr) {
    auto drop = static_cast<HDROP>(::GlobalLock(medium.hGlobal));
    if (drop != nullptr) {
      const UINT count = ::DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
      paths.reserve(count);
      for (UINT i = 0; i < count; ++i) {
        const UINT length = ::DragQueryFileW(drop, i, nullptr, 0);
        if (length == 0) {
          continue;
        }
        std::wstring utf16(static_cast<size_t>(length) + 1, L'\0');
        const UINT written =
            ::DragQueryFileW(drop, i, utf16.data(), length + 1);
        utf16.resize(written);
        std::string utf8 = Utf8FromUtf16(utf16.c_str());
        if (!utf8.empty()) {
          paths.push_back(std::move(utf8));
        }
      }
      ::GlobalUnlock(medium.hGlobal);
    }
  }
  ::ReleaseStgMedium(&medium);
  return paths;
}

// static
DWORD FileDropTarget::ChooseEffect(DWORD allowed_effects) {
  // Never advertise DROPEFFECT_MOVE: Moodiary copies/imports dropped files.
  if ((allowed_effects & DROPEFFECT_COPY) != 0) {
    return DROPEFFECT_COPY;
  }
  if ((allowed_effects & DROPEFFECT_LINK) != 0) {
    return DROPEFFECT_LINK;
  }
  return DROPEFFECT_NONE;
}

void FileDropTarget::ToLogicalPoint(POINTL screen_pt,
                                    double* x,
                                    double* y) const {
  HWND target =
      (content_hwnd_ && ::IsWindow(content_hwnd_)) ? content_hwnd_ : window_hwnd_;
  POINT client_pt = {screen_pt.x, screen_pt.y};
  double scale = 1.0;
  if (target && ::IsWindow(target)) {
    ::ScreenToClient(target, &client_pt);
    const UINT dpi = ::GetDpiForWindow(target);
    if (dpi > 0) {
      scale = static_cast<double>(dpi) / 96.0;
    }
  }
  *x = static_cast<double>(client_pt.x) / scale;
  *y = static_cast<double>(client_pt.y) / scale;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::DragEnter(IDataObject* data_object,
                                                    DWORD /*key_state*/,
                                                    POINTL pt,
                                                    DWORD* effect) {
  if (!effect) {
    return E_INVALIDARG;
  }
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
    POINT helper_pt = {pt.x, pt.y};
    helper_active_ = SUCCEEDED(
        helper_->DragEnter(window_hwnd_, data_object, &helper_pt, chosen));
  }

  if (chosen != DROPEFFECT_NONE) {
    double x = 0.0;
    double y = 0.0;
    ToLogicalPoint(pt, &x, &y);
    last_pt_ = pt;
    has_last_pt_ = true;
    if (callbacks_.on_enter) {
      callbacks_.on_enter(x, y, active_paths_);
    }
  } else {
    active_paths_.clear();
  }
  return S_OK;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::DragOver(DWORD /*key_state*/,
                                                   POINTL pt,
                                                   DWORD* effect) {
  if (!effect) {
    return E_INVALIDARG;
  }
  if (detached_ || active_paths_.empty()) {
    *effect = DROPEFFECT_NONE;
    return S_OK;
  }

  const DWORD chosen = ChooseEffect(*effect);
  *effect = chosen;

  if (helper_ && helper_active_) {
    POINT helper_pt = {pt.x, pt.y};
    helper_->DragOver(&helper_pt, chosen);
  }

  if (chosen == DROPEFFECT_NONE) {
    return S_OK;
  }

  // OLE fires DragOver repeatedly even when stationary; skip redundant points.
  if (!has_last_pt_ || pt.x != last_pt_.x || pt.y != last_pt_.y) {
    last_pt_ = pt;
    has_last_pt_ = true;
    double x = 0.0;
    double y = 0.0;
    ToLogicalPoint(pt, &x, &y);
    if (callbacks_.on_update) {
      callbacks_.on_update(x, y, active_paths_);
    }
  }
  return S_OK;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::DragLeave() {
  if (helper_ && helper_active_) {
    helper_->DragLeave();
  }
  helper_active_ = false;
  has_last_pt_ = false;
  const bool had_active_drag = !active_paths_.empty();
  active_paths_.clear();
  if (!detached_ && had_active_drag && callbacks_.on_exit) {
    callbacks_.on_exit();
  }
  return S_OK;
}

HRESULT STDMETHODCALLTYPE FileDropTarget::Drop(IDataObject* data_object,
                                               DWORD /*key_state*/,
                                               POINTL pt,
                                               DWORD* effect) {
  if (!effect) {
    return E_INVALIDARG;
  }
  const bool was_helper_active = helper_active_;
  helper_active_ = false;
  has_last_pt_ = false;
  active_paths_.clear();

  if (detached_) {
    *effect = DROPEFFECT_NONE;
    return S_OK;
  }

  std::vector<std::string> paths = ExtractFilePaths(data_object);
  const DWORD chosen = paths.empty() ? DROPEFFECT_NONE : ChooseEffect(*effect);
  *effect = chosen;

  if (helper_ && was_helper_active) {
    POINT helper_pt = {pt.x, pt.y};
    helper_->Drop(data_object, &helper_pt, chosen);
  }

  if (chosen == DROPEFFECT_NONE || paths.empty()) {
    if (callbacks_.on_exit) {
      callbacks_.on_exit();
    }
    return S_OK;
  }

  double x = 0.0;
  double y = 0.0;
  ToLogicalPoint(pt, &x, &y);
  if (callbacks_.on_drop) {
    callbacks_.on_drop(x, y, paths);
  }
  return S_OK;
}
