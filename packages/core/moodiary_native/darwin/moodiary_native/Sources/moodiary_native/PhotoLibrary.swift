#if os(iOS)
import Flutter
import Photos
import PhotosUI
import UIKit

func photoError(_ code: String, _ error: Error? = nil) -> PigeonError {
  PigeonError(code: code, message: error?.localizedDescription, details: nil)
}

func mapPhotoError(_ error: Error) -> PigeonError {
  if let known = error as? PigeonError { return known }
  if (error as? CocoaError)?.code == .fileWriteOutOfSpace { return photoError("noSpace", error) }
  if error is URLError { return photoError("offline", error) }
  switch (error as? PHPhotosError)?.code {
  case .userCancelled: return photoError("cancelled", error)
  case .networkError, .networkAccessRequired: return photoError("offline", error)
  case .notEnoughSpace: return photoError("noSpace", error)
  case .identifierNotFound, .missingResource: return photoError("notFound", error)
  default: return photoError("unknown", error)
  }
}

// A cancel may arrive while the worker is still resolving the asset.
final class PhotoRequest {
  private let lock = NSLock()
  private var cancelled = false
  private var handler: (() -> Void)?

  func onCancel(_ handler: @escaping () -> Void) {
    let alreadyCancelled = lock.withLock {
      self.handler = handler
      return cancelled
    }
    if alreadyCancelled { handler() }
  }

  func cancel() {
    let stop = lock.withLock {
      cancelled = true
      return handler
    }
    stop?()
  }

  func check() throws {
    if lock.withLock({ cancelled }) { throw photoError("cancelled") }
  }
}

final class PhotoLibrary: NSObject, PhotoLibraryApi, PHPhotoLibraryChangeObserver {
  private let events: PhotoLibraryEvents
  private let index = PhotoIndex()
  private var requests: [Int64: PhotoRequest] = [:]
  private var lastAccess: LibraryAccess?
  private var registered = false
  private var notification: DispatchWorkItem?

  init(messenger: FlutterBinaryMessenger) {
    events = PhotoLibraryEvents(binaryMessenger: messenger)
  }

  func access() -> LibraryAccess {
    switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
    case .authorized: return .full
    case .limited: return .limited
    case .denied, .restricted: return .deniedForever
    case .notDetermined: return .notDetermined
    @unknown default: return .denied
    }
  }

  @MainActor func request() async throws -> LibraryAccess {
    _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    if lastAccess != nil { refresh() }
    return access()
  }

  @MainActor func presentLimitedPicker() async throws {
    guard access() == .limited, var host = keyWindow()?.rootViewController else {
      throw photoError("noAccess")
    }
    while let presented = host.presentedViewController { host = presented }
    _ = await PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: host)
    changed()
  }

  func openSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
  }

  func observe() {
    if lastAccess == nil {
      NotificationCenter.default.addObserver(self, selector: #selector(refresh),
        name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    refresh()
  }

  @objc private func refresh() {
    let current = access()
    let previous = lastAccess
    lastAccess = current
    if !registered && (current == .full || current == .limited) {
      PHPhotoLibrary.shared().register(self)
      registered = true
    }
    if previous != nil && previous != current { changed() }
  }

  func photoLibraryDidChange(_ changeInstance: PHChange) {
    DispatchQueue.main.async { [weak self] in self?.changed() }
  }

  private func changed() {
    guard lastAccess != nil else { return }
    Task { await index.invalidate() }
    notification?.cancel()
    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      Task { @MainActor in try? await self.events.changed() }
    }
    notification = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
  }

  func detach() {
    lastAccess = nil
    notification?.cancel()
    NotificationCenter.default.removeObserver(self)
    if registered { PHPhotoLibrary.shared().unregisterChangeObserver(self) }
    for request in requests.values { request.cancel() }
    requests.removeAll()
  }

  private func requireAccess() throws {
    guard [.full, .limited].contains(access()) else { throw photoError("noAccess") }
  }

  @MainActor func albums(kind: LibraryKind) async throws -> [LibraryAlbum] {
    try requireAccess()
    observe()
    return try await index.albums(kind)
  }

  @MainActor func page(album: String?, kind: LibraryKind, offset: Int64, limit: Int64) async throws -> [LibraryAsset] {
    try requireAccess()
    observe()
    return try await index.page(album, kind, offset, limit)
  }

  @MainActor func save(path: String, isVideo: Bool) async throws -> LibraryAsset {
    try requireAccess()
    do { return try await index.save(path, isVideo) }
    catch { throw mapPhotoError(error) }
  }

  func cancel(token: Int64) { requests.removeValue(forKey: token)?.cancel() }

  @MainActor func thumbnail(id: String, size: Int64, exact: Bool, token: Int64) async throws -> LibraryPixels {
    try requireAccess()
    let request = PhotoRequest()
    requests[token] = request
    defer { requests[token] = nil }
    let asset = try await index.asset(id)
    return try await request.thumbnail(asset, size, exact)
  }

  @MainActor func exportFile(id: String, token: Int64) async throws -> LibraryFile {
    try requireAccess()
    let request = PhotoRequest()
    requests[token] = request
    defer { requests[token] = nil }
    let asset = try await index.asset(id)
    do {
      return try await request.export(asset) { [weak self] fraction in
        Task { @MainActor in
          guard let self, self.requests[token] != nil else { return }
          try? await self.events.progress(token: token, fraction: fraction)
        }
      }
    } catch { throw mapPhotoError(error) }
  }
}
#endif
