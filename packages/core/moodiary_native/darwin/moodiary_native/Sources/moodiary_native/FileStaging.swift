import Foundation
#if os(macOS)
import AppKit
#endif

final class FileStaging: FileStagingApi {
  func prepareDownloadDirectory(path: String) throws -> Int64 {
    #if os(macOS)
    var url = URL(fileURLWithPath: path, isDirectory: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)
    let attributes = try FileManager.default.attributesOfFileSystem(forPath: path)
    guard let free = attributes[.systemFreeSize] as? NSNumber else {
      throw CocoaError(.fileReadUnknown)
    }
    return free.int64Value
    #else
    throw CocoaError(.featureUnsupported)
    #endif
  }

  func replacementDirectory(destination: String) throws -> String {
    #if os(macOS)
    return try FileManager.default.url(
      for: .itemReplacementDirectory, in: .userDomainMask,
      appropriateFor: URL(fileURLWithPath: destination), create: true
    ).path
    #else
    throw CocoaError(.featureUnsupported)
    #endif
  }

  func publishExport(staged: String, destination: String) throws -> String? {
    #if os(macOS)
    if renamex_np(staged, destination, UInt32(RENAME_EXCL)) == 0 { return nil }
    let code = errno
    if code == EEXIST { return "exists" }
    throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
    #else
    throw CocoaError(.featureUnsupported)
    #endif
  }

  @MainActor func showSavePanel(suggestedName: String) async throws -> String? {
    #if os(macOS)
    let panel = NSSavePanel()
    panel.nameFieldStringValue = suggestedName
    panel.canCreateDirectories = true
    let response: NSApplication.ModalResponse
    if let window = NSApp.keyWindow ?? NSApp.mainWindow {
      response = await panel.beginSheetModal(for: window)
    } else {
      response = await panel.begin()
    }
    return response == .OK ? panel.url?.path : nil
    #else
    return nil
    #endif
  }
}
