#if os(iOS)
import Photos
import UniformTypeIdentifiers

// PHFetchResult faults in batches. Keep the current queries across page boundaries.
actor PhotoIndex {
  private struct Query: Hashable {
    let album: String?
    let kind: LibraryKind
    let from: Int64?
    let until: Int64?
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
    var predicates: [NSPredicate] = []
    switch query.kind {
    case .all: predicates.append(NSPredicate(format: "mediaType IN %@", [PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue]))
    case .image, .video:
      let type: PHAssetMediaType = query.kind == .image ? .image : .video
      predicates.append(NSPredicate(format: "mediaType == %d", type.rawValue))
    }
    if let from = query.from {
      predicates.append(NSPredicate(format: "creationDate >= %@", NSDate(timeIntervalSince1970: Double(from) / 1000)))
    }
    if let until = query.until {
      predicates.append(NSPredicate(format: "creationDate < %@", NSDate(timeIntervalSince1970: Double(until) / 1000)))
    }
    options.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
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
        let assets = try fetch(Query(album: id, kind: kind, from: nil, until: nil), collection: album)
        guard let newest = assets.firstObject else { continue }
        let value = LibraryAlbum(id: id, name: album.localizedTitle ?? "", count: Int64(assets.count),
          newestId: newest.localIdentifier, type: type)
        albums.insert(value, at: type == .recents ? 0 : albums.count)
      }
    }
    return albums
  }

  func page(_ album: String?, _ kind: LibraryKind, _ offset: Int64, _ limit: Int64,
            _ from: Int64?, _ until: Int64?) throws -> [LibraryAsset] {
    let assets = try fetch(Query(album: album, kind: kind, from: from, until: until))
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

  private func describe(_ asset: PHAsset) -> LibraryAsset {
    func ms(_ date: Date?) -> Int64 { Int64((date?.timeIntervalSince1970 ?? 0) * 1000) }
    var mime: String?
    if #available(iOS 26, *) { mime = asset.contentType.preferredMIMEType }
    return LibraryAsset(id: asset.localIdentifier, isVideo: asset.mediaType == .video,
      width: Int64(asset.pixelWidth), height: Int64(asset.pixelHeight), createdMs: ms(asset.creationDate),
      modifiedMs: ms(asset.modificationDate), durationMs: Int64((asset.duration * 1000).rounded()),
      isFavourite: asset.isFavorite, mime: mime)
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
