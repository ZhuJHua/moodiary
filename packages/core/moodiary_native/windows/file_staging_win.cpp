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
  return !ext.empty() && ext.size() <= 16 &&
         std::all_of(ext.begin(), ext.end(), [](wchar_t ch) {
           return std::iswalnum(ch) || ch == L'_' || ch == L'-';
         });
}

std::wstring FormatGuidHex(const GUID& g) {
  wchar_t buf[33];
  std::swprintf(buf, std::size(buf),
                L"%08lx%04x%04x%02x%02x%02x%02x%02x%02x%02x%02x",
                static_cast<unsigned long>(g.Data1), g.Data2, g.Data3,
                g.Data4[0], g.Data4[1], g.Data4[2], g.Data4[3], g.Data4[4],
                g.Data4[5], g.Data4[6], g.Data4[7]);
  return buf;
}

// Caller must be on an initialized STA thread.
ErrorOr<std::optional<std::string>> RunFileSaveDialog(
    HWND owner, const std::string& suggested_name) {
  auto fail = [](HRESULT hr) {
    return FlutterError("save_panel_failed", FormatHResult(hr));
  };

  ComPtr<IFileSaveDialog> dialog;
  HRESULT hr = CoCreateInstance(CLSID_FileSaveDialog, nullptr,
                                CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(dialog.Put()));
  if (FAILED(hr)) return fail(hr);

  DWORD options = 0;
  if (SUCCEEDED(dialog->GetOptions(&options))) {
    dialog->SetOptions(options | FOS_OVERWRITEPROMPT | FOS_PATHMUSTEXIST |
                       FOS_FORCEFILESYSTEM | FOS_NOREADONLYRETURN);
  }

  std::filesystem::path name_path(Utf8ToWide(suggested_name));
  std::wstring file_name = name_path.filename().wstring();
  if (file_name.empty()) file_name = L"file";

  std::wstring ext = name_path.extension().wstring();
  std::wstring ext_no_dot =
      (!ext.empty() && ext.front() == L'.') ? ext.substr(1) : std::wstring();

  std::wstring ext_label;
  std::wstring ext_spec;
  std::vector<COMDLG_FILTERSPEC> filters;
  const bool simple_ext = IsSimpleExtension(ext_no_dot);
  if (simple_ext) {
    std::wstring upper = ext_no_dot;
    for (wchar_t& ch : upper) ch = static_cast<wchar_t>(std::towupper(ch));
    ext_spec = L"*." + ext_no_dot;
    ext_label = upper + L" (" + ext_spec + L")";
    filters.push_back({ext_label.c_str(), ext_spec.c_str()});
  }
  filters.push_back({L"All Files (*.*)", L"*.*"});

  dialog->SetFileTypes(static_cast<UINT>(filters.size()), filters.data());
  dialog->SetFileTypeIndex(1);
  if (simple_ext) dialog->SetDefaultExtension(ext_no_dot.c_str());
  dialog->SetFileName(file_name.c_str());

  hr = dialog->Show((owner && IsWindow(owner)) ? owner : nullptr);
  if (hr == HRESULT_FROM_WIN32(ERROR_CANCELLED)) {
    return std::optional<std::string>(std::nullopt);
  }
  if (FAILED(hr)) return fail(hr);

  ComPtr<IShellItem> item;
  hr = dialog->GetResult(item.Put());
  if (FAILED(hr) || !item) return fail(hr);

  PWSTR raw_path = nullptr;
  hr = item->GetDisplayName(SIGDN_FILESYSPATH, &raw_path);
  if (FAILED(hr) || !raw_path) return fail(hr);
  std::string utf8_path = WideToUtf8(raw_path);
  CoTaskMemFree(raw_path);
  return std::optional<std::string>(std::move(utf8_path));
}

}  // namespace

FileStagingWin::FileStagingWin(flutter::PluginRegistrarWindows* registrar,
                               std::shared_ptr<UiThreadDispatcher> dispatcher)
    : registrar_(
          std::make_shared<flutter::PluginRegistrarWindows*>(registrar)),
      dispatcher_(std::move(dispatcher)) {}

FileStagingWin::~FileStagingWin() { *registrar_ = nullptr; }

ErrorOr<int64_t> FileStagingWin::PrepareDownloadDirectory(
    const std::string& path) {
  std::wstring wide_path = Utf8ToWide(path);
  if (wide_path.empty()) {
    return FlutterError("invalid_argument",
                        "Download directory path is empty.");
  }
  std::error_code ec;
  std::filesystem::create_directories(wide_path, ec);
  if (ec) return FlutterError("io_error", ec.message());

  ULARGE_INTEGER free_bytes = {};
  if (!GetDiskFreeSpaceExW(wide_path.c_str(), &free_bytes, nullptr, nullptr)) {
    return FlutterError("io_error", FormatWin32Error(GetLastError()));
  }
  constexpr ULONGLONG kMaxInt64 =
      static_cast<ULONGLONG>((std::numeric_limits<int64_t>::max)());
  return static_cast<int64_t>((std::min)(free_bytes.QuadPart, kMaxInt64));
}

ErrorOr<std::string> FileStagingWin::ReplacementDirectory(
    const std::string& destination) {
  std::wstring wide_dest = Utf8ToWide(destination);
  if (wide_dest.empty()) {
    return FlutterError("invalid_argument", "Destination path is empty.");
  }

  std::error_code ec;
  std::filesystem::path parent = std::filesystem::path(wide_dest).parent_path();
  if (parent.empty()) {
    parent = std::filesystem::current_path(ec);
  } else {
    std::filesystem::create_directories(parent, ec);
  }
  if (ec) return FlutterError("io_error", ec.message());

  for (int attempt = 0; attempt < 32; ++attempt) {
    GUID guid = {};
    if (HRESULT hr = CoCreateGuid(&guid); FAILED(hr)) {
      return FlutterError("io_error", FormatHResult(hr));
    }
    std::filesystem::path candidate =
        parent / (L".moodiary-stage-" + FormatGuidHex(guid));
    if (CreateDirectoryW(candidate.c_str(), nullptr)) {
      return WideToUtf8(candidate.wstring());
    }
    if (const DWORD err = GetLastError(); err != ERROR_ALREADY_EXISTS) {
      return FlutterError("io_error", FormatWin32Error(err));
    }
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
  std::weak_ptr<UiThreadDispatcher> weak_disp = dispatcher_;
  std::weak_ptr<flutter::PluginRegistrarWindows*> weak_reg = registrar_;

  // Defer past Pigeon dispatch before entering a modal Win32 message loop.
  dispatcher_->Post([reg = registrar_, weak_disp, weak_reg, suggested_name,
                     result = std::move(result)]() mutable {
    if (!*reg) return;
    HWND owner = GetRootWindow(*reg);
    ScopedComInit com(COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
    if (com.changed_mode()) {
      // Host UI thread is MTA; IFileSaveDialog requires STA.
      std::thread([owner, suggested_name, weak_disp, weak_reg,
                   result = std::move(result)]() mutable {
        ScopedComInit sta(COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
        ErrorOr<std::optional<std::string>> reply =
            sta.ok() ? RunFileSaveDialog(owner, suggested_name)
                     : ErrorOr<std::optional<std::string>>(FlutterError(
                           "com_init_failed", FormatHResult(sta.hr())));
        PostToUi(weak_disp, weak_reg,
                 [result = std::move(result), reply = std::move(reply)](
                     flutter::PluginRegistrarWindows* r) mutable {
                   if (r) result(std::move(reply));
                 });
      }).detach();
      return;
    }
    if (!com.ok()) {
      result(FlutterError("com_init_failed", FormatHResult(com.hr())));
      return;
    }
    auto reply = RunFileSaveDialog(owner, suggested_name);
    if (*reg) result(std::move(reply));
  });
}

}  // namespace moodiary_native
