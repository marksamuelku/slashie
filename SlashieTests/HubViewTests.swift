import SwiftUI
import Testing

@testable import Slashie

private let longName =
  "Quarterly planning for the platform migration team, phase two, with the design and research leads"

@MainActor @Test func `the open toast draws one line no wider than the floating panel's toast`()
  throws
{
  let ink = try #require(try Canvas(workspace: longName).ink)

  #expect(ink.width <= 512)
  #expect(try ink.height == #require(try Canvas(workspace: "Docs").ink).height)
}

@MainActor @Test func `the open toast keeps its counts whole when it truncates the name`() throws {
  let docs = try Canvas(workspace: "Docs")
  // Names ending in different letters share the padding and the counts; different counts share
  // only the padding.
  let counts = docs.trailingColumnsShared(with: try Canvas(workspace: "Mail"))
  let padding = docs.trailingColumnsShared(with: try Canvas(workspace: "Docs", tabs: 2))
  #expect(counts > padding)

  #expect(try Canvas(workspace: longName).trailingColumnsShared(with: docs) >= counts)
}

@MainActor @Test(arguments: [true, false])
func `another workspace's editor scrolls to what it is asked to reveal`(isSetting: Bool)
  async throws
{
  let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
  let hub = Hub(
    store: WorkspaceStore(fileURL: folder.appending(path: "workspaces.json")),
    settings: AppSettings(fileURL: folder.appending(path: "settings.json"), workspaces: []))
  let tabs = try (1...40).map {
    let url = try #require(URL(string: "https://example.com/\($0)"))
    return Item(kind: .tab(TabItem(title: "Tab \($0)", url: url)))
  }
  let acme = Workspace(name: "Acme", icon: "briefcase", groups: [LaunchGroup(items: tabs)])
  hub.add(acme)
  let globex = Workspace(name: "Globex", icon: "briefcase")
  hub.add(globex)
  hub.edit(globex.id)
  let window = NSWindow(
    contentRect: CGRect(x: -9000, y: -9000, width: 800, height: 600), styleMask: .borderless,
    backing: .buffered, defer: false)
  window.isReleasedWhenClosed = false
  let host = NSHostingView(rootView: HubView(hub: hub))
  window.contentView = host
  window.orderBack(nil)
  defer { window.close() }
  try await Task.sleep(for: .seconds(0.5))

  hub.edit(acme.id)
  hub.reveal = isSetting ? .setting(.browserProfile) : .item(tabs[39].id)
  try await Task.sleep(for: .seconds(1.5))

  func scrollViews(in view: NSView) -> [NSScrollView] {
    ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrollViews)
  }
  #expect(scrollViews(in: host).contains { $0.contentView.bounds.minY > 300 })
  #expect(hub.reveal == nil)
}

/// The toast as drawn, trailing-aligned in a canvas wider than any toast: a line that overflows
/// the toast's frame still lands on the canvas, where the frame's reported size would hide it.
private struct Canvas {
  let width: Int
  let height: Int
  let pixels: [UInt32]

  @MainActor init(workspace: String, tabs: Int = 1) throws {
    let toast = Hub.OpenToast(
      workspace: workspace, apps: [UUID()], tabs: Set((0..<tabs).map { _ in UUID() }), failed: [])
    let image = try #require(
      ImageRenderer(
        content: OpenToastView(toast: toast).frame(width: 1200, height: 120, alignment: .trailing)
      ).cgImage)
    var pixels = [UInt32](repeating: 0, count: image.width * image.height)
    try pixels.withUnsafeMutableBytes { buffer in
      let context = try #require(
        CGContext(
          data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
          bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    width = image.width
    height = image.height
    self.pixels = pixels
  }

  /// The size of everything drawn, in points (the renderer draws at 1×); nil when nothing is.
  var ink: CGSize? {
    let inked = pixels.indices.filter { pixels[$0] != 0 }
    guard let first = inked.first, let last = inked.last else { return nil }
    let columns = inked.map { $0 % width }
    return CGSize(
      width: columns.max()! - columns.min()! + 1, height: last / width - first / width + 1)
  }

  func trailingColumnsShared(with other: Canvas) -> Int {
    (0..<width).reversed().prefix { x in
      (0..<height).allSatisfy { y in
        let (a, b) = (pixels[y * width + x], other.pixels[y * width + x])
        // Two renders of the same toast differ by a level of antialiasing here and there.
        return [0, 8, 16, 24].allSatisfy { (shift: UInt32) in
          let difference: Int = Int((a >> shift) & 0xff) - Int((b >> shift) & 0xff)
          return abs(difference) <= 8
        }
      }
    }.count
  }
}
