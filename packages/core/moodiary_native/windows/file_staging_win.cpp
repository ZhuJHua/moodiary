#include "file_staging_win.h"

#include <shobjidl.h>

#include <algorithm>
#include <cwctype>
#include <filesystem>
#include <iterator>
#include <system_error>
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

// The runner initializes the UI thread as an OLE STA.
ErrorOr<std::optional<std::string>> RunFileSaveDialog(
    HWND owner, const std::string& suggested_name) {
  auto fail = [](HRESULT hr) {
    return FlutterError("save_panel_failed", FormatHResult(hr));
  };

  ComPtr<IFileSaveDialog> dialog;
  HRESULT hr = CoCreateInstance(CLSID_FileSaveDialog, nullptr,
                                CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(&dialog));
  if (FAILED(hr)) return fail(hr);

  DWORD options = 0;
  if (SUCCEEDED(dialog->GetOptions(&options))) {
    dialog->SetOptions(options | FOS_OVERWRITEPROMPT | FOS_PATHMUSTEXIST |
                       FOS_FORCEFILESYSTEM | FOS_NOREADONLYRETURN);
  }

  const std::wstring file_name = Utf8ToWide(suggested_name);
  const std::wstring ext = std::filesystem::path(file_name).extension();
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
  if (simple_ext) dialog->SetDefaultExtension(ext_no_dot.c_str());
  dialog->SetFileName(file_name.c_str());

  hr = dialog->Show(owner);
  if (hr == HRESULT_FROM_WIN32(ERROR_CANCELLED)) {
    return std::optional<std::string>(std::nullopt);
  }
  if (FAILED(hr)) return fail(hr);

  ComPtr<IShellItem> item;
  hr = dialog->GetResult(&item);
  if (FAILED(hr)) return fail(hr);

  PWSTR raw_path = nullptr;
  hr = item->GetDisplayName(SIGDN_FILESYSPATH, &raw_path);
  if (FAILED(hr)) return fail(hr);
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

  const auto space = std::filesystem::space(wide_path, ec);
  if (ec) return FlutterError("io_error", ec.message());
  return static_cast<int64_t>(space.available);
}

ErrorOr<std::string> FileStagingWin::ReplacementDirectory(
    const std::string& destination) {
  GUID guid = {};
  wchar_t guid_text[39];
  if (HRESULT hr = CoCreateGuid(&guid); FAILED(hr)) {
    return FlutterError("io_error", FormatHResult(hr));
  }
  StringFromGUID2(guid, guid_text, static_cast<int>(std::size(guid_text)));
  // The save panel only returns paths in existing directories.
  const std::filesystem::path directory =
      std::filesystem::path(Utf8ToWide(destination)).parent_path() /
      (std::wstring(L".moodiary-stage-") + guid_text);
  std::error_code ec;
  if (!std::filesystem::create_directory(directory, ec)) {
    return FlutterError("io_error", ec.message());
  }
  return WideToUtf8(directory.wstring());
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
  // Defer past Pigeon dispatch before entering a modal Win32 message loop.
  dispatcher_->Post([reg = registrar_, suggested_name,
                     result = std::move(result)] {
    if (!*reg) return;
    auto reply = RunFileSaveDialog(GetRootWindow(*reg), suggested_name);
    if (*reg) result(std::move(reply));
  });
}

}  // namespace moodiary_native
