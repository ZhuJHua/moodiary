#include "file_staging_win.h"

#include <objbase.h>
#include <shobjidl.h>

#include <algorithm>
#include <cstdio>
#include <cwctype>
#include <filesystem>
#include <limits>
#include <system_error>
#include <thread>
#include <utility>
#include <vector>

#include "win_utils.h"

namespace moodiary_native {

namespace {

using file_staging::ErrorOr;
using file_staging::FlutterError;

bool IsSimpleExtension(std::wstring_view ext) {
  if (ext.empty() || ext.size() > 16) {
    return false;
  }
  for (wchar_t ch : ext) {
    if (!std::iswalnum(ch) && ch != L'_' && ch != L'-') {
      return false;
    }
  }
  return true;
}

std::wstring FormatGuidHex(const GUID& guid) {
  wchar_t buf[33] = {};
  std::swprintf(buf, sizeof(buf) / sizeof(buf[0]),
                L"%08lx%04x%04x%02x%02x%02x%02x%02x%02x%02x%02x",
                static_cast<unsigned long>(guid.Data1), guid.Data2, guid.Data3,
                guid.Data4[0], guid.Data4[1], guid.Data4[2], guid.Data4[3],
                guid.Data4[4], guid.Data4[5], guid.Data4[6], guid.Data4[7]);
  return std::wstring(buf);
}

// Must execute on an STA thread with COM already initialized.
ErrorOr<std::optional<std::string>> RunFileSaveDialog(
    HWND owner, const std::string& suggested_name) {
  ComPtr<IFileSaveDialog> dialog;
  HRESULT hr = CoCreateInstance(CLSID_FileSaveDialog, nullptr,
                                CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(dialog.Put()));
  if (FAILED(hr)) {
    return FlutterError("save_panel_failed", FormatHResult(hr));
  }

  DWORD options = 0;
  if (SUCCEEDED(dialog->GetOptions(&options))) {
    dialog->SetOptions(options | FOS_OVERWRITEPROMPT | FOS_PATHMUSTEXIST |
                       FOS_FORCEFILESYSTEM | FOS_NOREADONLYRETURN);
  }

  std::wstring wide_name = Utf8ToWide(suggested_name);
  std::filesystem::path name_path(wide_name);
  std::wstring file_name = name_path.filename().wstring();
  if (file_name.empty()) {
    file_name = L"file";
  }

  std::wstring ext = name_path.extension().wstring();
  std::wstring ext_no_dot =
      (!ext.empty() && ext.front() == L'.') ? ext.substr(1) : std::wstring();

  std::wstring ext_label;
  std::wstring ext_spec;
  std::vector<COMDLG_FILTERSPEC> filters;
  if (IsSimpleExtension(ext_no_dot)) {
    std::wstring upper_ext = ext_no_dot;
    for (wchar_t& ch : upper_ext) {
      ch = static_cast<wchar_t>(std::towupper(ch));
    }
    ext_spec = L"*." + ext_no_dot;
    ext_label = upper_ext + L" (" + ext_spec + L")";
    filters.push_back({ext_label.c_str(), ext_spec.c_str()});
  }
  filters.push_back({L"All Files (*.*)", L"*.*"});

  dialog->SetFileTypes(static_cast<UINT>(filters.size()), filters.data());
  dialog->SetFileTypeIndex(1);
  if (IsSimpleExtension(ext_no_dot)) {
    dialog->SetDefaultExtension(ext_no_dot.c_str());
  }
  dialog->SetFileName(file_name.c_str());

  HWND valid_owner = (owner != nullptr && IsWindow(owner)) ? owner : nullptr;
  hr = dialog->Show(valid_owner);
  if (hr == HRESULT_FROM_WIN32(ERROR_CANCELLED)) {
    return std::optional<std::string>(std::nullopt);
  }
  if (FAILED(hr)) {
    return FlutterError("save_panel_failed", FormatHResult(hr));
  }

  ComPtr<IShellItem> item;
  hr = dialog->GetResult(item.Put());
  if (FAILED(hr) || !item) {
    return FlutterError("save_panel_failed", FormatHResult(hr));
  }

  PWSTR raw_path = nullptr;
  hr = item->GetDisplayName(SIGDN_FILESYSPATH, &raw_path);
  if (FAILED(hr) || raw_path == nullptr) {
    return FlutterError("save_panel_failed", FormatHResult(hr));
  }
  std::string utf8_path = WideToUtf8(raw_path);
  CoTaskMemFree(raw_path);
  return std::optional<std::string>(std::move(utf8_path));
}

}  // namespace

FileStagingWin::FileStagingWin(
    flutter::PluginRegistrarWindows* registrar,
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : anchor_(std::make_shared<Anchor>(Anchor{registrar})),
      dispatcher_(std::move(dispatcher)) {}

FileStagingWin::~FileStagingWin() { anchor_->registrar = nullptr; }

ErrorOr<int64_t> FileStagingWin::PrepareDownloadDirectory(
    const std::string& path) {
  std::wstring wide_path = Utf8ToWide(path);
  if (wide_path.empty()) {
    return FlutterError("invalid_argument",
                        "Download directory path is empty.");
  }

  std::error_code ec;
  std::filesystem::create_directories(std::filesystem::path(wide_path), ec);
  if (ec) {
    return FlutterError("io_error", ec.message());
  }

  ULARGE_INTEGER free_bytes_available = {};
  if (!GetDiskFreeSpaceExW(wide_path.c_str(), &free_bytes_available, nullptr,
                           nullptr)) {
    return FlutterError("io_error", FormatWin32Error(GetLastError()));
  }

  constexpr ULONGLONG kMaxInt64 =
      static_cast<ULONGLONG>((std::numeric_limits<int64_t>::max)());
  const ULONGLONG clamped =
      (std::min)(free_bytes_available.QuadPart, kMaxInt64);
  return static_cast<int64_t>(clamped);
}

ErrorOr<std::string> FileStagingWin::ReplacementDirectory(
    const std::string& destination) {
  std::wstring wide_dest = Utf8ToWide(destination);
  if (wide_dest.empty()) {
    return FlutterError("invalid_argument", "Destination path is empty.");
  }

  std::error_code ec;
  std::filesystem::path parent =
      std::filesystem::path(wide_dest).parent_path();
  if (parent.empty()) {
    parent = std::filesystem::current_path(ec);
    if (ec) {
      return FlutterError("io_error", ec.message());
    }
  } else {
    std::filesystem::create_directories(parent, ec);
    if (ec) {
      return FlutterError("io_error", ec.message());
    }
  }

  for (int attempt = 0; attempt < 32; ++attempt) {
    GUID guid = {};
    HRESULT hr = CoCreateGuid(&guid);
    if (FAILED(hr)) {
      return FlutterError("io_error", FormatHResult(hr));
    }
    std::filesystem::path candidate =
        parent / (L".moodiary-stage-" + FormatGuidHex(guid));
    if (CreateDirectoryW(candidate.c_str(), nullptr)) {
      return WideToUtf8(candidate.wstring());
    }
    const DWORD err = GetLastError();
    if (err == ERROR_ALREADY_EXISTS) {
      continue;
    }
    return FlutterError("io_error", FormatWin32Error(err));
  }

  return FlutterError("io_error",
                      "Unable to create a unique staging directory.");
}

ErrorOr<std::optional<std::string>> FileStagingWin::PublishExport(
    const std::string& staged, const std::string& destination) {
  std::wstring staged_w = Utf8ToWide(staged);
  std::wstring dest_w = Utf8ToWide(destination);
  if (staged_w.empty() || dest_w.empty()) {
    return FlutterError("invalid_argument",
                        "Staged or destination path is empty.");
  }

  if (MoveFileExW(staged_w.c_str(), dest_w.c_str(), 0)) {
    return std::optional<std::string>(std::nullopt);
  }
  const DWORD err = GetLastError();
  if (err == ERROR_ALREADY_EXISTS || err == ERROR_FILE_EXISTS) {
    return std::optional<std::string>("exists");
  }
  return FlutterError("io_error", FormatWin32Error(err));
}

void FileStagingWin::ShowSavePanel(
    const std::string& suggested_name,
    std::function<void(ErrorOr<std::optional<std::string>> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::shared_ptr<Anchor> anchor = anchor_;

  dispatcher_->Post([anchor, weak_dispatcher, suggested_name,
                     result = std::move(result)]() mutable {
    if (anchor->registrar == nullptr) {
      return;
    }
    HWND owner = GetRootWindow(anchor->registrar);
    ScopedComInit com(COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
    if (com.changed_mode()) {
      // Current thread is MTA; IFileSaveDialog requires an STA apartment.
      std::thread([owner, suggested_name, weak_dispatcher, anchor,
                   result = std::move(result)]() mutable {
        ScopedComInit sta(COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
        ErrorOr<std::optional<std::string>> reply =
            sta.ok() ? RunFileSaveDialog(owner, suggested_name)
                     : ErrorOr<std::optional<std::string>>(FlutterError(
                           "com_init_failed", FormatHResult(sta.hr())));
        if (auto disp = weak_dispatcher.lock()) {
          disp->Post([anchor, result = std::move(result),
                      reply = std::move(reply)]() mutable {
            if (anchor->registrar != nullptr) {
              result(std::move(reply));
            }
          });
        }
      }).detach();
      return;
    }
    if (!com.ok()) {
      result(FlutterError("com_init_failed", FormatHResult(com.hr())));
      return;
    }

    ErrorOr<std::optional<std::string>> reply =
        RunFileSaveDialog(owner, suggested_name);
    if (anchor->registrar != nullptr) {
      result(std::move(reply));
    }
  });
}

}  // namespace moodiary_native
