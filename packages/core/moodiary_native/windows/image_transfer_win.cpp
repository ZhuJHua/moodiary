#include "image_transfer_win.h"

#include <shellapi.h>
#include <wincodec.h>

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <cwchar>
#include <cwctype>
#include <filesystem>
#include <fstream>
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

struct BgraImage {
  UINT width = 0;
  UINT height = 0;
  std::vector<uint8_t> pixels;
};

struct EncodedClipboardImage {
  std::vector<uint8_t> png;
  std::vector<uint8_t> dib;
};

UINT PngClipboardFormat() {
  static const UINT format = RegisterClipboardFormatW(L"PNG");
  return format;
}

// Match Darwin: skip bitmap fallbacks when HTML/RTF accompanies plain text
// (e.g. Word/Excel selections).
bool ClipboardHasRichTextWithPlainText() {
  static const UINT cf_rtf = RegisterClipboardFormatW(L"Rich Text Format");
  const UINT cf_html = HtmlClipboardFormat();
  const bool has_rich = IsClipboardFormatAvailable(cf_html) ||
                        IsClipboardFormatAvailable(cf_rtf);
  if (!has_rich) return false;
  auto text = ReadClipboardText();
  return text && std::any_of(text->begin(), text->end(),
                             [](wchar_t ch) { return !std::iswspace(ch); });
}

const char* MimeTypeForExtension(std::wstring_view ext) {
  static constexpr struct {
    std::wstring_view ext;
    const char* mime;
  } kMap[] = {
      {L".png", "image/png"},   {L".jpg", "image/jpeg"},
      {L".jpeg", "image/jpeg"}, {L".jpe", "image/jpeg"},
      {L".jfif", "image/jpeg"}, {L".gif", "image/gif"},
      {L".webp", "image/webp"}, {L".bmp", "image/bmp"},
      {L".dib", "image/bmp"},   {L".tif", "image/tiff"},
      {L".tiff", "image/tiff"}, {L".heic", "image/heic"},
      {L".heif", "image/heif"}, {L".avif", "image/avif"},
      {L".ico", "image/x-icon"}, {L".svg", "image/svg+xml"},
  };
  for (const auto& entry : kMap) {
    if (ext.size() == entry.ext.size() &&
        _wcsnicmp(ext.data(), entry.ext.data(), ext.size()) == 0) {
      return entry.mime;
    }
  }
  return nullptr;
}

// GlobalAlloc rounds up allocations, leaving trailing slack bytes after IEND.
void TrimTrailingPngSlack(std::vector<uint8_t>& bytes) {
  static constexpr uint8_t kSig[8] = {0x89, 'P', 'N', 'G',
                                      0x0D, 0x0A, 0x1A, 0x0A};
  if (bytes.size() < 8 || std::memcmp(bytes.data(), kSig, 8) != 0) return;
  for (size_t offset = 8; offset + 12 <= bytes.size();) {
    const uint32_t len = (static_cast<uint32_t>(bytes[offset]) << 24) |
                         (static_cast<uint32_t>(bytes[offset + 1]) << 16) |
                         (static_cast<uint32_t>(bytes[offset + 2]) << 8) |
                         static_cast<uint32_t>(bytes[offset + 3]);
    const bool is_iend = std::memcmp(bytes.data() + offset + 4, "IEND", 4) == 0;
    const size_t total = static_cast<size_t>(len) + 12u;
    if (total > bytes.size() - offset) return;
    offset += total;
    if (is_iend) {
      bytes.resize(offset);
      return;
    }
  }
}

bool ReadFileExact(const std::filesystem::path& path, size_t max_bytes,
                   std::vector<uint8_t>& out) {
  std::error_code ec;
  const auto size = std::filesystem::file_size(path, ec);
  if (ec || size == 0 || size > max_bytes) return false;
  out.resize(static_cast<size_t>(size));
  std::ifstream file(path, std::ios::binary);
  file.read(reinterpret_cast<char*>(out.data()),
            static_cast<std::streamsize>(size));
  return file.good();
}

bool DecodeWicFrameToBgra(IWICImagingFactory* factory,
                          IWICBitmapDecoder* decoder, BgraImage& out) {
  ComPtr<IWICBitmapFrameDecode> frame;
  ComPtr<IWICFormatConverter> converter;
  if (FAILED(decoder->GetFrame(0, &frame)) ||
      FAILED(frame->GetSize(&out.width, &out.height)) || out.width == 0 ||
      out.height == 0 || out.width > kMaxImageDimension ||
      out.height > kMaxImageDimension ||
      FAILED(factory->CreateFormatConverter(&converter)) ||
      FAILED(converter->Initialize(frame.Get(), GUID_WICPixelFormat32bppBGRA,
                                   WICBitmapDitherTypeNone, nullptr, 0.0,
                                   WICBitmapPaletteTypeCustom))) {
    return false;
  }
  const UINT stride = out.width * 4u;
  const size_t bytes = static_cast<size_t>(stride) * out.height;
  if (bytes > kMaxTotalBytes) return false;
  out.pixels.resize(bytes);
  return SUCCEEDED(converter->CopyPixels(
      nullptr, stride, static_cast<UINT>(bytes), out.pixels.data()));
}

bool EncodeBgraToPng(IWICImagingFactory* factory, const BgraImage& img,
                     std::vector<uint8_t>& png_out) {
  ComPtr<IStream> stream;
  ComPtr<IWICBitmapEncoder> encoder;
  ComPtr<IWICBitmapFrameEncode> frame;
  WICPixelFormatGUID fmt = GUID_WICPixelFormat32bppBGRA;
  const UINT stride = img.width * 4u;
  if (FAILED(CreateStreamOnHGlobal(nullptr, TRUE, &stream)) ||
      FAILED(factory->CreateEncoder(GUID_ContainerFormatPng, nullptr,
                                    &encoder)) ||
      FAILED(encoder->Initialize(stream.Get(), WICBitmapEncoderNoCache)) ||
      FAILED(encoder->CreateNewFrame(&frame, nullptr)) ||
      FAILED(frame->Initialize(nullptr)) ||
      FAILED(frame->SetSize(img.width, img.height)) ||
      FAILED(frame->SetPixelFormat(&fmt)) ||
      FAILED(frame->WritePixels(img.height, stride, stride * img.height,
                                const_cast<BYTE*>(img.pixels.data()))) ||
      FAILED(frame->Commit()) || FAILED(encoder->Commit())) {
    return false;
  }
  STATSTG stat = {};
  HGLOBAL hmem = nullptr;
  if (FAILED(stream->Stat(&stat, STATFLAG_NONAME)) ||
      stat.cbSize.QuadPart == 0 || stat.cbSize.QuadPart > kMaxTotalBytes ||
      FAILED(GetHGlobalFromStream(stream.Get(), &hmem)) || !hmem) {
    return false;
  }
  ScopedGlobalLock lock(hmem);
  if (!lock) return false;
  const auto* ptr = static_cast<const uint8_t*>(lock.data());
  png_out.assign(ptr, ptr + static_cast<size_t>(stat.cbSize.QuadPart));
  return true;
}

bool ConvertDibToPng(const std::vector<uint8_t>& dib,
                     std::vector<uint8_t>& png_out) {
  if (dib.size() < sizeof(BITMAPINFOHEADER)) return false;
  ScopedComInit com;

  BITMAPINFOHEADER bih = {};
  std::memcpy(&bih, dib.data(), sizeof(bih));
  if (bih.biSize < sizeof(BITMAPINFOHEADER) || bih.biSize > dib.size()) {
    return false;
  }

  DWORD color_table = 0;
  if (bih.biBitCount <= 8) {
    const DWORD colors =
        bih.biClrUsed ? bih.biClrUsed : (1u << bih.biBitCount);
    color_table = colors * static_cast<DWORD>(sizeof(RGBQUAD));
  } else if (bih.biSize == sizeof(BITMAPINFOHEADER) &&
             (bih.biCompression == BI_BITFIELDS ||
              bih.biCompression == kBiAlphaBitfields)) {
    color_table = (bih.biCompression == BI_BITFIELDS ? 3u : 4u) *
                  static_cast<DWORD>(sizeof(DWORD));
  } else if (bih.biClrUsed > 0) {
    color_table = bih.biClrUsed * static_cast<DWORD>(sizeof(RGBQUAD));
  }

  const size_t bmp_size = sizeof(BITMAPFILEHEADER) + dib.size();
  if (bmp_size > kMaxTotalBytes) return false;

  BITMAPFILEHEADER bfh = {};
  bfh.bfType = 0x4D42;
  bfh.bfSize = static_cast<DWORD>(bmp_size);
  const size_t off_bits = sizeof(BITMAPFILEHEADER) + bih.biSize + color_table;
  bfh.bfOffBits = static_cast<DWORD>(
      off_bits <= bmp_size ? off_bits : sizeof(BITMAPFILEHEADER) + bih.biSize);

  HGLOBAL hmem = GlobalAlloc(GMEM_MOVEABLE, bmp_size);
  if (!hmem) return false;
  {
    ScopedGlobalLock lock(hmem);
    if (!lock) {
      GlobalFree(hmem);
      return false;
    }
    auto* dst = static_cast<uint8_t*>(lock.data());
    std::memcpy(dst, &bfh, sizeof(bfh));
    std::memcpy(dst + sizeof(bfh), dib.data(), dib.size());
  }

  ComPtr<IStream> stream;
  if (FAILED(CreateStreamOnHGlobal(hmem, TRUE, &stream))) {
    GlobalFree(hmem);
    return false;
  }

  ComPtr<IWICImagingFactory> factory;
  ComPtr<IWICBitmapDecoder> decoder;
  BgraImage img;
  if (FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                              CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(&factory))) ||
      FAILED(factory->CreateDecoderFromStream(stream.Get(), nullptr,
                                              WICDecodeMetadataCacheOnLoad,
                                              &decoder)) ||
      !DecodeWicFrameToBgra(factory.Get(), decoder.Get(), img)) {
    return false;
  }

  // Some GDI apps place opaque 32-bit DIBs with zeroed alpha bytes.
  bool any_alpha = false;
  for (size_t i = 3; i < img.pixels.size(); i += 4) {
    if (img.pixels[i] != 0) {
      any_alpha = true;
      break;
    }
  }
  if (!any_alpha) {
    for (size_t i = 3; i < img.pixels.size(); i += 4) img.pixels[i] = 255;
  }
  return EncodeBgraToPng(factory.Get(), img, png_out);
}

bool LoadImageForClipboard(const std::wstring& path,
                           EncodedClipboardImage& out) {
  ScopedComInit com;

  ComPtr<IWICImagingFactory> factory;
  ComPtr<IWICBitmapDecoder> decoder;
  BgraImage img;
  if (FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                              CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(&factory))) ||
      FAILED(factory->CreateDecoderFromFilename(
          path.c_str(), nullptr, GENERIC_READ, WICDecodeMetadataCacheOnDemand,
          &decoder)) ||
      !DecodeWicFrameToBgra(factory.Get(), decoder.Get(), img)) {
    return false;
  }
  GUID container = {};
  const bool is_png = SUCCEEDED(decoder->GetContainerFormat(&container)) &&
                      container == GUID_ContainerFormatPng;
  if (!(is_png ? ReadFileExact(path, kMaxTotalBytes, out.png)
               : EncodeBgraToPng(factory.Get(), img, out.png))) {
    return false;
  }

  // Bottom-up 24bpp BI_RGB CF_DIB (composited over white) for legacy apps.
  const size_t dib_stride = ((static_cast<size_t>(img.width) * 3u) + 3u) & ~3u;
  const size_t dib_pixels_size = dib_stride * img.height;
  if (dib_pixels_size > kMaxTotalBytes) return false;

  out.dib.assign(sizeof(BITMAPINFOHEADER) + dib_pixels_size, 0);
  BITMAPINFOHEADER bih = {};
  bih.biSize = sizeof(BITMAPINFOHEADER);
  bih.biWidth = static_cast<LONG>(img.width);
  bih.biHeight = static_cast<LONG>(img.height);
  bih.biPlanes = 1;
  bih.biBitCount = 24;
  bih.biCompression = BI_RGB;
  bih.biSizeImage = static_cast<DWORD>(dib_pixels_size);
  std::memcpy(out.dib.data(), &bih, sizeof(bih));

  const UINT bgra_stride = img.width * 4u;
  uint8_t* dib_pixels = out.dib.data() + sizeof(BITMAPINFOHEADER);
  for (UINT y = 0; y < img.height; ++y) {
    const uint8_t* src = img.pixels.data() + static_cast<size_t>(y) * bgra_stride;
    uint8_t* dst =
        dib_pixels + static_cast<size_t>(img.height - 1u - y) * dib_stride;
    for (UINT x = 0; x < img.width; ++x) {
      const uint8_t a = src[x * 4u + 3u];
      const uint32_t inv_a = 255u - a;
      for (size_t c = 0; c < 3; ++c) {
        dst[x * 3u + c] =
            a == 255 ? src[x * 4u + c]
                     : static_cast<uint8_t>(
                           (src[x * 4u + c] * a + 255u * inv_a + 127u) / 255u);
      }
    }
  }
  return true;
}

bool CopyClipboardHandleBytes(UINT format, size_t max_bytes,
                              std::vector<uint8_t>& out) {
  if (!IsClipboardFormatAvailable(format)) return false;
  HGLOBAL handle = GetClipboardData(format);
  const size_t size = handle ? GlobalSize(handle) : 0;
  if (size == 0 || size > max_bytes) return false;
  ScopedGlobalLock lock(handle);
  if (!lock) return false;
  const auto* ptr = static_cast<const uint8_t*>(lock.data());
  out.assign(ptr, ptr + size);
  return true;
}

}  // namespace

ImageTransferWin::ImageTransferWin(
    flutter::PluginRegistrarWindows* registrar,
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : registrar_(registrar), dispatcher_(std::move(dispatcher)) {}

void ImageTransferWin::ReadContentUri(
    const std::string& uri,
    std::function<void(ErrorOr<std::optional<std::vector<uint8_t>>> reply)>
        result) {
  result(std::optional<std::vector<uint8_t>>(std::nullopt));
}

void ImageTransferWin::ReadClipboardImages(
    const int64_t* max_count,
    std::function<void(ErrorOr<::flutter::EncodableList> reply)> result) {
  const auto limit =
      static_cast<size_t>(std::min<int64_t>(max_count ? *max_count : 20, 20));

  ScopedClipboard clipboard;
  if (!clipboard.Open(GetRootWindow(registrar_))) {
    result(flutter::EncodableList{});
    return;
  }

  if (IsClipboardFormatAvailable(CF_HDROP)) {
    std::vector<std::wstring> paths;
    if (HDROP hdrop = static_cast<HDROP>(GetClipboardData(CF_HDROP))) {
      const UINT count = DragQueryFileW(hdrop, 0xFFFFFFFFu, nullptr, 0);
      paths.reserve(count);
      for (UINT i = 0; i < count; ++i) {
        const UINT chars = DragQueryFileW(hdrop, i, nullptr, 0);
        if (chars == 0) continue;
        std::wstring path(chars + 1, L'\0');
        if (const UINT n = DragQueryFileW(hdrop, i, path.data(), chars + 1);
            n > 0) {
          path.resize(n);
          paths.push_back(std::move(path));
        }
      }
    }
    // Fall through to PNG/DIB while the clipboard is still open when empty.
    if (!paths.empty()) {
      clipboard.Close();
      std::thread([paths = std::move(paths), limit, dispatcher = dispatcher_,
                   result = std::move(result)] {
        flutter::EncodableList images;
        images.reserve(std::min(paths.size(), limit));
        size_t remaining = kMaxTotalBytes;
        for (const std::filesystem::path path : paths) {
          if (images.size() >= limit) break;
          const char* mime = MimeTypeForExtension(path.extension().wstring());
          std::vector<uint8_t> bytes;
          if (!mime || !ReadFileExact(path, remaining, bytes)) continue;
          remaining -= bytes.size();
          images.push_back(flutter::CustomEncodableValue(TransferredImage(
              bytes, mime, WideToUtf8(path.filename().wstring()))));
        }
        dispatcher->Post([result, images = std::move(images)] {
          result(images);
        });
      }).detach();
      return;
    }
  }

  if (ClipboardHasRichTextWithPlainText()) {
    clipboard.Close();
    result(flutter::EncodableList{});
    return;
  }

  std::vector<uint8_t> png_bytes;
  if (CopyClipboardHandleBytes(PngClipboardFormat(), kMaxTotalBytes,
                               png_bytes)) {
    clipboard.Close();
    TrimTrailingPngSlack(png_bytes);
    result(flutter::EncodableList{flutter::CustomEncodableValue(
        TransferredImage(png_bytes, "image/png", "image.png"))});
    return;
  }

  // Windows synthesizes each DIB format from the other.
  std::vector<uint8_t> dib;
  CopyClipboardHandleBytes(CF_DIBV5, kMaxTotalBytes, dib);
  clipboard.Close();
  if (dib.empty()) {
    result(flutter::EncodableList{});
    return;
  }

  std::thread([dib = std::move(dib), dispatcher = dispatcher_,
               result = std::move(result)] {
    std::vector<uint8_t> png;
    flutter::EncodableList images;
    if (ConvertDibToPng(dib, png)) {
      images.push_back(flutter::CustomEncodableValue(
          TransferredImage(png, "image/png", "image.png")));
    }
    dispatcher->Post([result, images = std::move(images)] { result(images); });
  }).detach();
}

void ImageTransferWin::WriteClipboardImage(
    const std::string& path,
    std::function<void(ErrorOr<bool> reply)> result) {
  std::thread([this, wide_path = Utf8ToWide(path), dispatcher = dispatcher_,
               result = std::move(result)] {
    EncodedClipboardImage encoded;
    const bool decoded = LoadImageForClipboard(wide_path, encoded);
    dispatcher->Post([this, decoded, encoded = std::move(encoded), result] {
      ScopedClipboard clipboard;
      if (!decoded || !clipboard.Open(GetRootWindow(registrar_)) ||
          !EmptyClipboard()) {
        result(false);
        return;
      }
      const bool wrote_png = SetClipboardBytes(
          PngClipboardFormat(), encoded.png.data(), encoded.png.size());
      const bool wrote_dib =
          SetClipboardBytes(CF_DIB, encoded.dib.data(), encoded.dib.size());
      result(wrote_png || wrote_dib);
    });
  }).detach();
}

}  // namespace moodiary_native
