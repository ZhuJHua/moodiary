#if os(iOS)
import Flutter
import Photos
import UIKit
import UniformTypeIdentifiers

func imageOptions(_ exact: Bool) -> PHImageRequestOptions {
  let options = PHImageRequestOptions()
  // The fast format fails for assets whose previews the system has not generated yet.
  options.deliveryMode = .highQualityFormat
  options.resizeMode = exact ? .exact : .fast
  options.isNetworkAccessAllowed = true
  return options
}

extension PhotoRequest {
  func thumbnail(_ asset: PHAsset, _ size: Int64, _ exact: Bool,
                 _ manager: PHCachingImageManager) async throws -> LibraryPixels {
    try check()
    let target = CGSize(width: Int(size), height: Int(size))
    let image: UIImage = try await withCheckedThrowingContinuation { continuation in
      // PhotoKit may drop the reply of a cancelled request, so cancelling answers as well.
      let lock = NSLock()
      var waiting: CheckedContinuation<UIImage, Error>? = continuation
      func reply(_ result: Result<UIImage, Error>) {
        lock.withLock { defer { waiting = nil }; return waiting }?.resume(with: result)
      }
      let id = manager.requestImage(for: asset, targetSize: target, contentMode: .aspectFit,
        options: imageOptions(exact)) { image, info in
          if info?[PHImageCancelledKey] as? Bool == true {
            reply(.failure(photoError("cancelled")))
          } else if let image {
            reply(.success(image))
          } else if let error = info?[PHImageErrorKey] as? Error {
            reply(.failure(mapPhotoError(error)))
          } else {
            reply(.failure(photoError(info?[PHImageResultIsInCloudKey] as? Bool == true ? "offline" : "notFound")))
          }
        }
      onCancel {
        manager.cancelImageRequest(id)
        reply(.failure(photoError("cancelled")))
      }
    }
    try check()
    let source = image.size
    let scale = min(image.scale, CGFloat(size) / max(source.width, source.height))
    let width = max(1, Int((source.width * scale).rounded()))
    let height = max(1, Int((source.height * scale).rounded()))
    let stride = width * 4
    var data = Data(count: stride * height)
    try data.withUnsafeMutableBytes { bytes in
      guard let context = CGContext(data: bytes.baseAddress, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: stride, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
      else { throw photoError("unknown") }
      context.translateBy(x: 0, y: CGFloat(height))
      context.scaleBy(x: 1, y: -1)
      UIGraphicsPushContext(context)
      image.draw(in: CGRect(x: 0, y: 0, width: width, height: height))
      UIGraphicsPopContext()
    }
    return LibraryPixels(rgba: FlutterStandardTypedData(bytes: data), width: Int64(width),
      height: Int64(height), rowBytes: Int64(stride))
  }

  func export(_ asset: PHAsset, allowNetwork: Bool = false, progress: @escaping (Double) -> Void) async throws -> LibraryFile {
    try check()
    let video = asset.mediaType == .video
    let resources = PHAssetResource.assetResources(for: asset)
    // Prefer the rendered edit. For a Live Photo export the still, never the paired movie.
    let rendered: PHAssetResourceType = video ? .fullSizeVideo : .fullSizePhoto
    let original: PHAssetResourceType = video ? .video : .photo
    guard let resource = resources.first(where: { $0.type == rendered })
      ?? resources.first(where: { $0.type == original }) else { throw photoError("notFound") }
    let type = UTType(resource.uniformTypeIdentifier)
    let name = resource.originalFilename
    let ext = type?.preferredFilenameExtension ?? (name as NSString).pathExtension
    let root = try FileManager.default.url(for: .cachesDirectory, in: .userDomainMask,
      appropriateFor: nil, create: true)
    let base = root.appendingPathComponent(UUID().uuidString)
    let partial = base.appendingPathExtension("part")
    let final = base.appendingPathExtension(ext)
    defer { try? FileManager.default.removeItem(at: partial) }
    try Data().write(to: partial)
    let handle = try FileHandle(forWritingTo: partial)
    defer { try? handle.close() }
    let options = PHAssetResourceRequestOptions()
    options.isNetworkAccessAllowed = allowNetwork
    if allowNetwork { options.progressHandler = progress }
    let manager = PHAssetResourceManager.default()
    do {
      try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
        // PhotoKit serializes both handlers on the same background queue.
        var failure: Error?
        let id = manager.requestData(for: resource, options: options) { chunk in
          guard failure == nil else { return }
          do { try handle.write(contentsOf: chunk) }
          catch {
            failure = error
            self.cancel()
          }
        } completionHandler: { error in
          if let error = failure ?? error { continuation.resume(throwing: error) }
          else { continuation.resume() }
        }
        onCancel { manager.cancelDataRequest(id) }
      }
    } catch let error as NSError where !allowNetwork && error.domain == PHPhotosErrorDomain
        && error.code == PHPhotosError.Code.networkAccessRequired.rawValue {
      // Only a remote original emits download progress, even for a large local video.
      try check()
      progress(0)
      return try await export(asset, allowNetwork: true, progress: progress)
    }
    try handle.close()
    try check()
    try FileManager.default.moveItem(at: partial, to: final)
    return LibraryFile(path: final.path, mime: type?.preferredMIMEType ?? "application/octet-stream", name: name)
  }
}
#endif
