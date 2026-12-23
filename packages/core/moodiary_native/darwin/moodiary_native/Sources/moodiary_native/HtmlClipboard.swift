#if os(iOS)
import UIKit
import UniformTypeIdentifiers
#elseif os(macOS)
import AppKit
#endif

final class HtmlClipboard: HtmlClipboardApi {
  #if os(macOS)
  @MainActor func read() async throws -> HtmlClipboardContent? {
    let board = NSPasteboard.general
    let html = board.data(forType: .html).flatMap(ClipboardItemLoader.text)
    let text = board.string(forType: .string)
    guard html != nil || text != nil else { return nil }
    return HtmlClipboardContent(text: text ?? "", html: html)
  }

  func write(content: HtmlClipboardContent) throws {
    let item = NSPasteboardItem()
    item.setString(content.text, forType: .string)
    if let html = content.html { item.setData(Data(html.utf8), forType: .html) }
    let board = NSPasteboard.general
    board.clearContents()
    if !board.writeObjects([item]) { throw CocoaError(.fileWriteUnknown) }
  }
  #else
  @MainActor func read() async throws -> HtmlClipboardContent? {
    let board = UIPasteboard.general
    let html = board.data(forPasteboardType: "public.html").flatMap(ClipboardItemLoader.text)
      ?? board.value(forPasteboardType: "public.html") as? String
    if let html { return HtmlClipboardContent(text: board.string ?? "", html: html) }
    let providers = board.itemProviders
    var plain = board.string ?? ""
    for provider in providers {
      if let type = provider.registeredTypeIdentifiers.first(where: {
        UTType($0)?.conforms(to: .plainText) == true
      }), let data = try? await ClipboardItemLoader.load(provider, type: type) {
        plain = ClipboardItemLoader.text(data) ?? plain
      }
      if provider.hasItemConformingToTypeIdentifier("public.html"),
        let data = try? await ClipboardItemLoader.load(provider, type: "public.html"),
        let html = ClipboardItemLoader.text(data) {
        return HtmlClipboardContent(text: plain, html: html)
      }
    }
    return plain.isEmpty ? nil : HtmlClipboardContent(text: plain, html: nil)
  }

  func write(content: HtmlClipboardContent) throws {
    var item: [String: Any] = ["public.utf8-plain-text": content.text]
    if let html = content.html { item["public.html"] = Data(html.utf8) }
    UIPasteboard.general.items = [item]
  }
  #endif
}
