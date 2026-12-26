#include "image_transfer_win.h"

#include <objbase.h>
#include <shellapi.h>
#include <wincodec.h>

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <cwchar>
#include <cwctype>
#include <filesystem>
#include <optional>
#include <string>
#include <string_view>
#include <thread>
#include <utility>
#include <vector>

#include "win_utils.h"

namespace moodiary_native {

namespace {

using image_transfer::ErrorOr;
using image_transfer::TransferredImage;

constexpr size_t kMaxTotalBytes = 128u * 1024u * 1024u;
constexpr UINT kMaxImageDimension = 32768u;
constexpr DWORD kBiAlphaBitfields = 6u;

UINT GetPngClipboardFormat() {
  static const UINT format = RegisterClipboardFormatW(L"PNG");
  return format;
}

UINT GetHtmlClipboardFormat() {
  static const UINT format = RegisterClipboardFormatW(L"HTML Format");
  return format;
}

UINT GetRtfClipboardFormat() {
  static const UINT format = RegisterClipboardFormatW(L"Rich Text Format");
  return format;
}

// Match Darwin's rich-text guard: when HTML or RTF is paired with non-blank
// plain text (e.g. Word/Excel selections), skip bitmap fallbacks.
bool ClipboardHasRichTextWithPlainText() {
  const UINT cf_html = GetHtmlClipboardFormat();
  const UINT cf_rtf = GetRtfClipboardFormat();
  const bool has_rich = (cf_html != 0 && IsClipboardFormatAvailable(cf_html)) ||
                        (cf_rtf != 0 && IsClipboardFormatAvailable(cf_rtf));
  if (!has_rich || !IsClipboardFormatAvailable(CF_UNICODETEXT)) {
    return false;
  }
  HGLOBAL handle = GetClipboardData(CF_UNICODETEXT);
  if (handle == nullptr) {
    return false;
  }
  const size_t alloc_size = GlobalSize(handle);
  ScopedGlobalLock lock(handle);
  if (!lock || alloc_size < sizeof(wchar_t)) {
    return false;
  }
  const auto* chars = static_cast<const wchar_t*>(lock.data());
  const size_t len = wcsnlen(chars, alloc_size / sizeof(wchar_t));
  for (size_t i = 0; i < len; ++i) {
    if (!std::iswspace(chars[i])) {
      return true;
    }
  }
  return false;
}

std::optional<std::string> MimeTypeForExtension(std::wstring_view ext) {
  std::wstring lower;
  lower.reserve(ext.size());
  for (wchar_t ch : ext) {
    lower.push_back(static_cast<wchar_t>(std::towlower(ch)));
  }
  if (lower == L".png") return "image/png";
  if (lower == L".jpg" || lower == L".jpeg" || lower == L".jpe" ||
      lower == L".jfif") {
    return "image/jpeg";
  }
  if (lower == L".gif") return "image/gif";
  if (lower == L".webp") return "image/webp";
  if (lower == L".bmp" || lower == L".dib") return "image/bmp";
  if (lower == L".tif" || lower == L".tiff") return "image/tiff";
  if (lower == L".heic") return "image/heic";
  if (lower == L".heif") return "image/heif";
  if (lower == L".avif") return "image/avif";
  if (lower == L".ico") return "image/x-icon";
  if (lower == L".svg") return "image/svg+xml";
  return std::nullopt;
}

// Trim trailing GlobalAlloc slack bytes after a valid PNG IEND chunk.
void TrimTrailingPngSlack(std::vector<uint8_t>& bytes) {
  static constexpr uint8_t kPngSig[8] = {0x89, 'P', 'N', 'G',
                                         0x0D, 0x0A, 0x1A, 0x0A};
  if (bytes.size() < 8 || std::memcmp(bytes.data(), kPngSig, 8) != 0) {
    return;
  }
  size_t offset = 8;
  while (offset + 12 <= bytes.size()) {
    const uint32_t length =
        (static_cast<uint32_t>(bytes[offset]) << 24) |
        (static_cast<uint32_t>(bytes[offset + 1]) << 16) |
        (static_cast<uint32_t>(bytes[offset + 2]) << 8) |
        static_cast<uint32_t>(bytes[offset + 3]);
    const bool is_iend =
        bytes[offset + 4] == 'I' && bytes[offset + 5] == 'E' &&
        bytes[offset + 6] == 'N' && bytes[offset + 7] == 'D';
    const size_t chunk_total = static_cast<size_t>(length) + 12u;
    if (chunk_total > bytes.size() - offset) {
      return;
    }
    offset += chunk_total;
    if (is_iend) {
      bytes.resize(offset);
      return;
    }
  }
}

bool ReadFileExact(const std::wstring& path, size_t max_bytes,
                   std::vector<uint8_t>& out) {
  WIN32_FILE_ATTRIBUTE_DATA attrs = {};
  if (!GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &attrs)) {
    return false;
  }
  if ((attrs.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) {
    return false;
  }
  ULARGE_INTEGER file_size = {};
  file_size.LowPart = attrs.nFileSizeLow;
  file_size.HighPart = attrs.nFileSizeHigh;
  if (file_size.QuadPart == 0 || file_size.QuadPart > max_bytes) {
    return false;
  }

  HANDLE file =
      CreateFileW(path.c_str(), GENERIC_READ,
                  FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                  nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) {
    return false;
  }

  const size_t expected = static_cast<size_t>(file_size.QuadPart);
  out.resize(expected);
  size_t total_read = 0;
  bool ok = true;
  while (total_read < expected) {
    const DWORD to_read = static_cast<DWORD>(
        (std::min<size_t>)(expected - total_read, 4u * 1024u * 1024u));
    DWORD read_now = 0;
    if (!ReadFile(file, out.data() + total_read, to_read, &read_now, nullptr) ||
        read_now == 0) {
      ok = false;
      break;
    }
    total_read += read_now;
  }
  CloseHandle(file);
  if (!ok || total_read != expected) {
    out.clear();
    return false;
  }
  return true;
}

bool EncodeBgraToPng(IWICImagingFactory* factory, UINT width, UINT height,
                     const uint8_t* bgra_pixels, UINT stride,
                     const WICPixelFormatGUID& pixel_format,
                     std::vector<uint8_t>& png_out) {
  ComPtr<IStream> stream;
  if (FAILED(CreateStreamOnHGlobal(nullptr, TRUE, stream.Put()))) {
    return false;
  }

  ComPtr<IWICBitmapEncoder> encoder;
  if (FAILED(factory->CreateEncoder(GUID_ContainerFormatPng, nullptr,
                                    encoder.Put()))) {
    return false;
  }
  if (FAILED(encoder->Initialize(stream.Get(), WICBitmapEncoderNoCache))) {
    return false;
  }

  ComPtr<IWICBitmapFrameEncode> frame;
  if (FAILED(encoder->CreateNewFrame(frame.Put(), nullptr))) {
    return false;
  }
  if (FAILED(frame->Initialize(nullptr))) {
    return false;
  }
  if (FAILED(frame->SetSize(width, height))) {
    return false;
  }
  WICPixelFormatGUID target_format = pixel_format;
  if (FAILED(frame->SetPixelFormat(&target_format))) {
    return false;
  }
  if (FAILED(frame->WritePixels(height, stride, stride * height,
                                const_cast<BYTE*>(bgra_pixels)))) {
    return false;
  }
  if (FAILED(frame->Commit()) || FAILED(encoder->Commit())) {
    return false;
  }

  STATSTG stat = {};
  if (FAILED(stream->Stat(&stat, STATFLAG_NONAME))) {
    return false;
  }
  if (stat.cbSize.QuadPart == 0 || stat.cbSize.QuadPart > kMaxTotalBytes) {
    return false;
  }

  HGLOBAL hmem = nullptr;
  if (FAILED(GetHGlobalFromStream(stream.Get(), &hmem)) || hmem == nullptr) {
    return false;
  }
  ScopedGlobalLock lock(hmem);
  if (!lock) {
    return false;
  }
  const size_t png_size = static_cast<size_t>(stat.cbSize.QuadPart);
  png_out.resize(png_size);
  std::memcpy(png_out.data(), lock.data(), png_size);
  return true;
}

bool ConvertDibToPng(const std::vector<uint8_t>& dib_bytes,
                     std::vector<uint8_t>& png_out) {
  if (dib_bytes.size() < sizeof(BITMAPINFOHEADER)) {
    return false;
  }

  ScopedComInit com(COINIT_MULTITHREADED);
  if (!com.ok()) {
    return false;
  }

  BITMAPINFOHEADER bih = {};
  std::memcpy(&bih, dib_bytes.data(), sizeof(bih));
  if (bih.biSize < sizeof(BITMAPINFOHEADER) || bih.biSize > dib_bytes.size()) {
    return false;
  }

  DWORD color_table_bytes = 0;
  if (bih.biBitCount <= 8) {
    const DWORD colors =
        bih.biClrUsed != 0 ? bih.biClrUsed : (1u << bih.biBitCount);
    color_table_bytes = colors * static_cast<DWORD>(sizeof(RGBQUAD));
  } else if (bih.biSize == sizeof(BITMAPINFOHEADER) &&
             bih.biCompression == BI_BITFIELDS) {
    color_table_bytes = 3u * static_cast<DWORD>(sizeof(DWORD));
  } else if (bih.biSize == sizeof(BITMAPINFOHEADER) &&
             bih.biCompression == kBiAlphaBitfields) {
    color_table_bytes = 4u * static_cast<DWORD>(sizeof(DWORD));
  } else if (bih.biClrUsed > 0) {
    color_table_bytes = bih.biClrUsed * static_cast<DWORD>(sizeof(RGBQUAD));
  }

  const size_t bmp_size = sizeof(BITMAPFILEHEADER) + dib_bytes.size();
  if (bmp_size > kMaxTotalBytes) {
    return false;
  }

  BITMAPFILEHEADER bfh = {};
  bfh.bfType = 0x4D42;  // 'BM'
  bfh.bfSize = static_cast<DWORD>(bmp_size);
  const size_t off_bits =
      sizeof(BITMAPFILEHEADER) + bih.biSize + color_table_bytes;
  bfh.bfOffBits = static_cast<DWORD>(
      off_bits <= bmp_size ? off_bits : sizeof(BITMAPFILEHEADER) + bih.biSize);

  HGLOBAL bmp_handle = GlobalAlloc(GMEM_MOVEABLE, bmp_size);
  if (bmp_handle == nullptr) {
    return false;
  }
  {
    ScopedGlobalLock lock(bmp_handle);
    if (!lock) {
      GlobalFree(bmp_handle);
      return false;
    }
    auto* dst = static_cast<uint8_t*>(lock.data());
    std::memcpy(dst, &bfh, sizeof(bfh));
    std::memcpy(dst + sizeof(bfh), dib_bytes.data(), dib_bytes.size());
  }

  ComPtr<IStream> bmp_stream;
  if (FAILED(CreateStreamOnHGlobal(bmp_handle, TRUE, bmp_stream.Put()))) {
    GlobalFree(bmp_handle);
    return false;
  }

  ComPtr<IWICImagingFactory> factory;
  if (FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                              CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(factory.Put())))) {
    return false;
  }

  ComPtr<IWICBitmapDecoder> decoder;
  if (FAILED(factory->CreateDecoderFromStream(
          bmp_stream.Get(), nullptr, WICDecodeMetadataCacheOnLoad,
          decoder.Put()))) {
    return false;
  }

  ComPtr<IWICBitmapFrameDecode> frame;
  if (FAILED(decoder->GetFrame(0, frame.Put()))) {
    return false;
  }

  UINT width = 0;
  UINT height = 0;
  if (FAILED(frame->GetSize(&width, &height)) || width == 0 || height == 0 ||
      width > kMaxImageDimension || height > kMaxImageDimension) {
    return false;
  }

  ComPtr<IWICFormatConverter> converter;
  if (FAILED(factory->CreateFormatConverter(converter.Put()))) {
    return false;
  }
  if (FAILED(converter->Initialize(frame.Get(), GUID_WICPixelFormat32bppBGRA,
                                   WICBitmapDitherTypeNone, nullptr, 0.0,
                                   WICBitmapPaletteTypeCustom))) {
    return false;
  }

  const UINT stride = width * 4u;
  const size_t pixel_bytes = static_cast<size_t>(stride) * height;
  if (pixel_bytes > kMaxTotalBytes) {
    return false;
  }
  std::vector<uint8_t> pixels(pixel_bytes);
  if (FAILED(converter->CopyPixels(nullptr, stride,
                                   static_cast<UINT>(pixel_bytes),
                                   pixels.data()))) {
    return false;
  }

  // Some Windows GDI apps place opaque 32-bit DIBs with zeroed alpha bytes.
  bool any_non_zero_alpha = false;
  for (size_t i = 3; i < pixels.size(); i += 4) {
    if (pixels[i] != 0) {
      any_non_zero_alpha = true;
      break;
    }
  }
  if (!any_non_zero_alpha) {
    for (size_t i = 3; i < pixels.size(); i += 4) {
      pixels[i] = 255;
    }
  }

  return EncodeBgraToPng(factory.Get(), width, height, pixels.data(), stride,
                         GUID_WICPixelFormat32bppBGRA, png_out);
}

struct EncodedClipboardImage {
  std::vector<uint8_t> png_bytes;
  std::vector<uint8_t> dib_bytes;
};

bool LoadImageForClipboard(const std::wstring& path,
                           EncodedClipboardImage& out) {
  ScopedComInit com(COINIT_MULTITHREADED);
  if (!com.ok()) {
    return false;
  }

  ComPtr<IWICImagingFactory> factory;
  if (FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                              CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(factory.Put())))) {
    return false;
  }

  ComPtr<IWICBitmapDecoder> decoder;
  if (FAILED(factory->CreateDecoderFromFilename(
          path.c_str(), nullptr, GENERIC_READ, WICDecodeMetadataCacheOnDemand,
          decoder.Put()))) {
    return false;
  }

  ComPtr<IWICBitmapFrameDecode> frame;
  if (FAILED(decoder->GetFrame(0, frame.Put()))) {
    return false;
  }

  UINT width = 0;
  UINT height = 0;
  if (FAILED(frame->GetSize(&width, &height)) || width == 0 || height == 0 ||
      width > kMaxImageDimension || height > kMaxImageDimension) {
    return false;
  }

  ComPtr<IWICFormatConverter> converter;
  if (FAILED(factory->CreateFormatConverter(converter.Put()))) {
    return false;
  }
  if (FAILED(converter->Initialize(frame.Get(), GUID_WICPixelFormat32bppBGRA,
                                   WICBitmapDitherTypeNone, nullptr, 0.0,
                                   WICBitmapPaletteTypeCustom))) {
    return false;
  }

  const UINT bgra_stride = width * 4u;
  const size_t bgra_size = static_cast<size_t>(bgra_stride) * height;
  if (bgra_size > kMaxTotalBytes) {
    return false;
  }
  std::vector<uint8_t> bgra(bgra_size);
  if (FAILED(converter->CopyPixels(nullptr, bgra_stride,
                                   static_cast<UINT>(bgra_size),
                                   bgra.data()))) {
    return false;
  }

  if (!EncodeBgraToPng(factory.Get(), width, height, bgra.data(), bgra_stride,
                       GUID_WICPixelFormat32bppBGRA, out.png_bytes)) {
    return false;
  }

  // Build bottom-up 24bpp BI_RGB CF_DIB (alpha composited over white) for broad
  // compatibility with legacy Windows apps like Paint, Word, and WeChat.
  const size_t dib_stride = ((static_cast<size_t>(width) * 3u) + 3u) & ~3u;
  const size_t dib_pixel_bytes = dib_stride * height;
  if (dib_pixel_bytes > kMaxTotalBytes) {
    return false;
  }

  out.dib_bytes.assign(sizeof(BITMAPINFOHEADER) + dib_pixel_bytes, 0);
  BITMAPINFOHEADER bih = {};
  bih.biSize = sizeof(BITMAPINFOHEADER);
  bih.biWidth = static_cast<LONG>(width);
  bih.biHeight = static_cast<LONG>(height);  // positive = bottom-up
  bih.biPlanes = 1;
  bih.biBitCount = 24;
  bih.biCompression = BI_RGB;
  bih.biSizeImage = static_cast<DWORD>(dib_pixel_bytes);
  std::memcpy(out.dib_bytes.data(), &bih, sizeof(bih));

  uint8_t* dib_pixels = out.dib_bytes.data() + sizeof(BITMAPINFOHEADER);
  for (UINT y = 0; y < height; ++y) {
    const uint8_t* src_row =
        bgra.data() + static_cast<size_t>(y) * bgra_stride;
    uint8_t* dst_row =
        dib_pixels + static_cast<size_t>(height - 1u - y) * dib_stride;
    for (UINT x = 0; x < width; ++x) {
      const uint8_t b = src_row[x * 4u + 0u];
      const uint8_t g = src_row[x * 4u + 1u];
      const uint8_t r = src_row[x * 4u + 2u];
      const uint8_t a = src_row[x * 4u + 3u];
      if (a == 255) {
        dst_row[x * 3u + 0u] = b;
        dst_row[x * 3u + 1u] = g;
        dst_row[x * 3u + 2u] = r;
      } else {
        const uint32_t inv_a = 255u - a;
        dst_row[x * 3u + 0u] =
            static_cast<uint8_t>((b * a + 255u * inv_a + 127u) / 255u);
        dst_row[x * 3u + 1u] =
            static_cast<uint8_t>((g * a + 255u * inv_a + 127u) / 255u);
        dst_row[x * 3u + 2u] =
            static_cast<uint8_t>((r * a + 255u * inv_a + 127u) / 255u);
      }
    }
  }
  return true;
}

bool CopyClipboardHandleBytes(UINT format, size_t max_bytes,
                              std::vector<uint8_t>& out) {
  if (!IsClipboardFormatAvailable(format)) {
    return false;
  }
  HGLOBAL handle = GetClipboardData(format);
  if (handle == nullptr) {
    return false;
  }
  const size_t size = GlobalSize(handle);
  if (size == 0 || size > max_bytes) {
    return false;
  }
  ScopedGlobalLock lock(handle);
  if (!lock) {
    return false;
  }
  out.resize(size);
  std::memcpy(out.data(), lock.data(), size);
  return true;
}

bool SetClipboardGlobalBytes(UINT format, const std::vector<uint8_t>& data) {
  if (data.empty()) {
    return false;
  }
  HGLOBAL handle = GlobalAlloc(GMEM_MOVEABLE, data.size());
  if (handle == nullptr) {
    return false;
  }
  {
    ScopedGlobalLock lock(handle);
    if (!lock) {
      GlobalFree(handle);
      return false;
    }
    std::memcpy(lock.data(), data.data(), data.size());
  }
  if (SetClipboardData(format, handle) == nullptr) {
    GlobalFree(handle);
    return false;
  }
  return true;
}

}  // namespace

ImageTransferWin::ImageTransferWin(
    flutter::PluginRegistrarWindows* registrar,
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : anchor_(std::make_shared<Anchor>(Anchor{registrar})),
      dispatcher_(std::move(dispatcher)) {}

ImageTransferWin::~ImageTransferWin() { anchor_->registrar = nullptr; }

void ImageTransferWin::ReadContentUri(
    const std::string& uri,
    std::function<void(ErrorOr<std::optional<std::vector<uint8_t>>> reply)>
        result) {
  result(std::optional<std::vector<uint8_t>>(std::nullopt));
}

void ImageTransferWin::ReadClipboardImages(
    const int64_t* max_count,
    std::function<void(ErrorOr<::flutter::EncodableList> reply)> result) {
  const int64_t limit =
      std::clamp<int64_t>(max_count != nullptr ? *max_count : 20, 0, 20);
  if (limit == 0) {
    result(flutter::EncodableList{});
    return;
  }

  ScopedClipboard clipboard;
  if (!clipboard.Open(GetRootWindow(anchor_->registrar))) {
    result(flutter::EncodableList{});
    return;
  }

  // 1. Check CF_HDROP (copied files from Explorer).
  if (IsClipboardFormatAvailable(CF_HDROP)) {
    std::vector<std::wstring> file_paths;
    if (HDROP hdrop = static_cast<HDROP>(GetClipboardData(CF_HDROP))) {
      const UINT count = DragQueryFileW(hdrop, 0xFFFFFFFFu, nullptr, 0);
      file_paths.reserve(count);
      for (UINT i = 0; i < count; ++i) {
        const UINT chars = DragQueryFileW(hdrop, i, nullptr, 0);
        if (chars == 0) {
          continue;
        }
        std::wstring path(chars + 1, L'\0');
        const UINT written = DragQueryFileW(hdrop, i, path.data(), chars + 1);
        if (written > 0) {
          path.resize(written);
          file_paths.push_back(std::move(path));
        }
      }
    }
    if (!file_paths.empty()) {
      clipboard.Close();
      std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
      std::shared_ptr<Anchor> anchor = anchor_;
      std::thread([paths = std::move(file_paths), limit, weak_dispatcher,
                   anchor, result = std::move(result)]() mutable {
        flutter::EncodableList images;
        size_t remaining = kMaxTotalBytes;
        for (const std::wstring& path : paths) {
          if (static_cast<int64_t>(images.size()) >= limit || remaining == 0) {
            break;
          }
          std::filesystem::path fs_path(path);
          auto mime = MimeTypeForExtension(fs_path.extension().wstring());
          if (!mime.has_value()) {
            continue;
          }
          std::vector<uint8_t> bytes;
          if (!ReadFileExact(path, remaining, bytes)) {
            continue;
          }
          remaining -= bytes.size();
          std::string name = WideToUtf8(fs_path.filename().wstring());
          if (name.empty()) {
            name = "image.png";
          }
          images.push_back(flutter::CustomEncodableValue(
              TransferredImage(bytes, *mime, name)));
        }
        if (auto disp = weak_dispatcher.lock()) {
          disp->Post([anchor, result = std::move(result),
                      images = std::move(images)]() mutable {
            if (anchor->registrar != nullptr) {
              result(std::move(images));
            }
          });
        }
      }).detach();
      return;
    }
  }

  if (ClipboardHasRichTextWithPlainText()) {
    clipboard.Close();
    result(flutter::EncodableList{});
    return;
  }

  // 2. Check registered "PNG" clipboard format.
  const UINT cf_png = GetPngClipboardFormat();
  std::vector<uint8_t> png_bytes;
  if (cf_png != 0 &&
      CopyClipboardHandleBytes(cf_png, kMaxTotalBytes, png_bytes)) {
    clipboard.Close();
    TrimTrailingPngSlack(png_bytes);
    flutter::EncodableList images;
    images.push_back(flutter::CustomEncodableValue(
        TransferredImage(png_bytes, "image/png", "image.png")));
    result(std::move(images));
    return;
  }

  // 3. Check CF_DIBV5 / CF_DIB and convert to PNG via WIC.
  std::vector<uint8_t> primary_dib;
  std::vector<uint8_t> fallback_dib;
  if (CopyClipboardHandleBytes(CF_DIBV5, kMaxTotalBytes, primary_dib)) {
    CopyClipboardHandleBytes(CF_DIB, kMaxTotalBytes, fallback_dib);
  } else {
    CopyClipboardHandleBytes(CF_DIB, kMaxTotalBytes, primary_dib);
  }
  clipboard.Close();

  if (primary_dib.empty()) {
    result(flutter::EncodableList{});
    return;
  }

  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::shared_ptr<Anchor> anchor = anchor_;
  std::thread([primary = std::move(primary_dib),
               fallback = std::move(fallback_dib), weak_dispatcher, anchor,
               result = std::move(result)]() mutable {
    std::vector<uint8_t> encoded_png;
    bool ok = ConvertDibToPng(primary, encoded_png);
    if (!ok && !fallback.empty()) {
      ok = ConvertDibToPng(fallback, encoded_png);
    }
    flutter::EncodableList images;
    if (ok && !encoded_png.empty()) {
      images.push_back(flutter::CustomEncodableValue(
          TransferredImage(encoded_png, "image/png", "image.png")));
    }
    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([anchor, result = std::move(result),
                  images = std::move(images)]() mutable {
        if (anchor->registrar != nullptr) {
          result(std::move(images));
        }
      });
    }
  }).detach();
}

void ImageTransferWin::WriteClipboardImage(
    const std::string& path,
    std::function<void(ErrorOr<bool> reply)> result) {
  std::wstring wide_path = Utf8ToWide(path);
  if (wide_path.empty()) {
    result(false);
    return;
  }

  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::shared_ptr<Anchor> anchor = anchor_;
  std::thread([wide_path = std::move(wide_path), weak_dispatcher, anchor,
               result = std::move(result)]() mutable {
    EncodedClipboardImage encoded;
    bool decoded = LoadImageForClipboard(wide_path, encoded);
    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([anchor, decoded, encoded = std::move(encoded),
                  result = std::move(result)]() mutable {
        if (anchor->registrar == nullptr) {
          return;
        }
        if (!decoded) {
          result(false);
          return;
        }
        ScopedClipboard clipboard;
        if (!clipboard.Open(GetRootWindow(anchor->registrar)) ||
            !EmptyClipboard()) {
          result(false);
          return;
        }
        const UINT cf_png = GetPngClipboardFormat();
        bool wrote_png =
            cf_png != 0 && SetClipboardGlobalBytes(cf_png, encoded.png_bytes);
        bool wrote_dib = SetClipboardGlobalBytes(CF_DIB, encoded.dib_bytes);
        result(wrote_png || wrote_dib);
      });
    }
  }).detach();
}

}  // namespace moodiary_native
