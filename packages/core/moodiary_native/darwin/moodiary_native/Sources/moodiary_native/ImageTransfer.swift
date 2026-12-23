#if os(iOS)
import Flutter
import UIKit
#elseif os(macOS)
import FlutterMacOS
import AppKit
#endif
import UniformTypeIdentifiers

final class ImageTransfer: ImageTransferApi {
  func readContentUri(uri: String) async throws -> FlutterStandardTypedData? { nil }

  private static let byteLimit = 128 * 1024 * 1024

  private static func fileImages(_ urls: [URL], limit: Int) async -> [TransferredImage] {
    await Task.detached {
      var images: [TransferredImage] = []
      var remaining = byteLimit
      for url in urls {
        if images.count >= limit || remaining == 0 { break }
        guard let image = fileImage(url, remaining: remaining) else { continue }
        remaining -= image.bytes.data.count
        images.append(image)
      }
      return images
    }.value
  }

  private static func fileImage(_ url: URL, remaining: Int) -> TransferredImage? {
    guard url.isFileURL, let type = UTType(filenameExtension: url.pathExtension),
      type.conforms(to: .image) else { return nil }
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }
    guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
      size > 0, size <= remaining, let file = try? FileHandle(forReadingFrom: url) else { return nil }
    defer { try? file.close() }
    guard let data = try? file.read(upToCount: size + 1), data.count == size else { return nil }
    return image(data, type: type, name: url.lastPathComponent)
  }

  #if os(macOS)
  @MainActor func readClipboardImages(maxCount: Int64?) async throws -> [TransferredImage] {
    let limit = min(20, Int(maxCount ?? 20))
    guard limit > 0 else { return [] }
    let board = NSPasteboard.general
    if let urls = board.readObjects(
      forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]
    ) as? [URL], !urls.isEmpty {
      // Finder also supplies a TIFF icon for non-image files.
      return await Self.fileImages(urls, limit: limit)
    }
    if let types = board.types, types.contains(where: { [.html, .rtf, .rtfd].contains($0) }),
      !(board.string(forType: .string) ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return [] }
    if let data = board.data(forType: .png) {
      guard data.count <= Self.byteLimit else { return [] }
      return [Self.image(data, type: .png, name: nil)]
    }
    guard let bitmap = board.data(forType: .tiff) ?? NSImage(pasteboard: board)?.tiffRepresentation,
      bitmap.count <= Self.byteLimit,
      let png = NSBitmapImageRep(data: bitmap)?.representation(using: .png, properties: [:]),
      png.count <= Self.byteLimit
    else { return [] }
    return [Self.image(png, type: .png, name: nil)]
  }

  @MainActor func writeClipboardImage(path: String) async throws -> Bool {
    guard let image = NSImage(contentsOfFile: path) else { return false }
    let board = NSPasteboard.general
    board.clearContents()
    guard board.writeObjects([image]) else { return false }
    let url = URL(fileURLWithPath: path)
    if let type = UTType(filenameExtension: url.pathExtension), type.isDeclared,
      type.conforms(to: .image), let data = try? Data(contentsOf: url) {
      board.setData(data, forType: NSPasteboard.PasteboardType(type.identifier))
    }
    return true
  }
  #elseif os(iOS)
  private enum ProviderImageLoad: Sendable {
    case loaded(Data)
    case tooLarge
    case unavailable
  }

  private static func loadProviderImage(
    _ provider: NSItemProvider, type: String, maxBytes: Int
  ) async -> ProviderImageLoad {
    await withCheckedContinuation { continuation in
      provider.loadFileRepresentation(forTypeIdentifier: type) { url, _ in
        guard let url else {
          continuation.resume(returning: .unavailable)
          return
        }
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
          guard size > 0 else {
            continuation.resume(returning: .unavailable)
            return
          }
          guard size <= maxBytes else {
            continuation.resume(returning: .tooLarge)
            return
          }
          if let file = try? FileHandle(forReadingFrom: url) {
            defer { try? file.close() }
            if let data = try? file.read(upToCount: size + 1), data.count == size {
              continuation.resume(returning: .loaded(data))
              return
            }
          }
          continuation.resume(returning: .unavailable)
          return
        }
        if let file = try? FileHandle(forReadingFrom: url) {
          defer { try? file.close() }
          if let data = try? file.read(upToCount: maxBytes + 1) {
            continuation.resume(returning: data.count <= maxBytes ? .loaded(data) : .tooLarge)
            return
          }
        }
        continuation.resume(returning: .unavailable)
      }
    }
  }

  @MainActor func readClipboardImages(maxCount: Int64?) async throws -> [TransferredImage] {
    let limit = min(20, Int(maxCount ?? 20))
    guard limit > 0 else { return [] }
    let board = UIPasteboard.general
    var remaining = Self.byteLimit
    var images: [TransferredImage] = []
    for provider in board.itemProviders {
      if images.count >= limit || remaining == 0 { break }
      guard let identifier = provider.registeredTypeIdentifiers.first(where: {
        UTType($0)?.conforms(to: .image) == true
      }), let type = UTType(identifier) else { continue }
      let data: Data
      switch await Self.loadProviderImage(provider, type: identifier, maxBytes: remaining) {
      case .loaded(let loaded):
        data = loaded
      case .tooLarge:
        continue
      case .unavailable:
        guard let loaded = try? await ClipboardItemLoader.load(provider, type: identifier) else {
          continue
        }
        guard loaded.count <= remaining else { continue }
        data = loaded
      }
      remaining -= data.count
      images.append(Self.image(data, type: type, name: provider.suggestedName))
    }
    if !images.isEmpty { return images }
    if let data = board.image?.pngData(), data.count <= remaining {
      return [Self.image(data, type: .png, name: nil)]
    }
    return await Self.fileImages(board.urls ?? [], limit: limit)
  }

  @MainActor func writeClipboardImage(path: String) async throws -> Bool {
    guard let image = UIImage(contentsOfFile: path) else { return false }
    UIPasteboard.general.image = image
    return true
  }
  #endif

  private static func image(_ data: Data, type: UTType, name: String?) -> TransferredImage {
    TransferredImage(bytes: FlutterStandardTypedData(bytes: data),
      mime: type.preferredMIMEType ?? "image/png",
      name: name ?? "image.\(type.preferredFilenameExtension ?? "png")")
  }
}
