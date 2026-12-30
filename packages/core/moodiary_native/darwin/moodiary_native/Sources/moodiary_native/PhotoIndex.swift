#if os(iOS)
import Photos

// PHFetchResult faults in batches. Keep the current queries across page boundaries.
actor PhotoIndex {
  private struct Query: Hashable {
    let album: String?
    let kind: LibraryKind
  }

  private var results: [Query: PHFetchResult<PHAsset>] = [:]
  private let recent = NSCache<NSString, PHAsset>()

  init() { recent.countLimit = 512 }

  func invalidate() {
    results.removeAll()
    recent.removeAllObjects()
  }

  private func fetch(_ query: Query, collection: PHAssetCollection? = nil) throws -> PHFetchResult<PHAsset> {
    if let cached = results[query] { return cached }
    let options = PHFetchOptions()
    let types: [PHAssetMediaType]
    switch query.kind {
    case .all: types = [.image, .video]
    case .image: types = [.image]
    case .video: types = [.video]
    }
    options.predicate = NSPredicate(format: "mediaType IN %@", types.map(\.rawValue))
    options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
    let result: PHFetchResult<PHAsset>
    if let id = query.album {
      guard let group = collection ?? PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [id], options: nil).firstObject
      else { throw photoError("notFound") }
      result = PHAsset.fetchAssets(in: group, options: options)
    } else {
      result = PHAsset.fetchAssets(with: options)
    }
    if collection != nil { return result }
    if results.count >= 16 { results.removeAll() }
    results[query] = result
    return result
  }

  func albums(_ kind: LibraryKind) async throws -> [LibraryAlbum] {
    var albums: [LibraryAlbum] = []
    let groups = [
      PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: .any, options: nil),
      PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil),
    ]
    for group in groups {
      for index in 0..<group.count {
        await Task.yield()
        let album = group.object(at: index)
        let type: LibraryAlbumType
        switch album.assetCollectionSubtype {
        case .smartAlbumAllHidden: continue
        case .smartAlbumUserLibrary: type = .recents
        case .smartAlbumFavorites: type = .favourites
        case .smartAlbumScreenshots: type = .screenshots
        case .smartAlbumVideos: type = .videos
        case .smartAlbumSelfPortraits: type = .selfies
        default: type = .other
        }
        let id = album.localIdentifier
        let assets = try fetch(Query(album: id, kind: kind), collection: album)
        guard let newest = assets.firstObject else { continue }
        let value = LibraryAlbum(id: id, name: album.localizedTitle ?? "", count: Int64(assets.count),
          newestId: newest.localIdentifier, type: type)
        albums.insert(value, at: type == .recents ? 0 : albums.count)
      }
    }
    return albums
  }

  func page(_ album: String?, _ kind: LibraryKind, _ offset: Int64, _ limit: Int64) throws -> [LibraryAsset] {
    let assets = try fetch(Query(album: album, kind: kind))
    guard offset >= 0, offset < assets.count, limit > 0 else { return [] }
    let start = Int(offset)
    let range = start..<(start + min(Int(limit), assets.count - start))
    return assets.objects(at: IndexSet(integersIn: range)).map { asset in
      recent.setObject(asset, forKey: asset.localIdentifier as NSString)
      return describe(asset)
    }
  }

  func asset(_ id: String) throws -> PHAsset {
    if let cached = recent.object(forKey: id as NSString) { return cached }
    guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject,
      !asset.isHidden else { throw photoError("notFound") }
    return asset
  }

  func existing(_ ids: [String]) -> [String] {
    let assets = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
    return assets.objects(at: IndexSet(integersIn: 0..<assets.count)).filter { !$0.isHidden }.map(\.localIdentifier)
  }

  private func describe(_ asset: PHAsset) -> LibraryAsset {
    func ms(_ date: Date?) -> Int64 { Int64((date?.timeIntervalSince1970 ?? 0) * 1000) }
    return LibraryAsset(id: asset.localIdentifier, isVideo: asset.mediaType == .video,
      width: Int64(asset.pixelWidth), height: Int64(asset.pixelHeight), createdMs: ms(asset.creationDate),
      modifiedMs: ms(asset.modificationDate), durationMs: Int64((asset.duration * 1000).rounded()))
  }

  func save(_ path: String, _ video: Bool) async throws -> LibraryAsset {
    let url = URL(fileURLWithPath: path)
    var id: String?
    try await PHPhotoLibrary.shared().performChanges {
      let creation = PHAssetCreationRequest.forAsset()
      creation.addResource(with: video ? .video : .photo, fileURL: url, options: nil)
      id = creation.placeholderForCreatedAsset?.localIdentifier
    }
    invalidate()
    guard let id else { throw photoError("notFound") }
    return try describe(asset(id))
  }
}
#endif
