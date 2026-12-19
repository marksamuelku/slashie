import ApplicationServices
import Foundation
import Testing

@testable import Slashie

struct WindowLayoutTests {
  static let builtIn = Display(
    id: UUID(), name: "Built-in Retina Display",
    frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
    visibleFrame: CGRect(x: 0, y: 25, width: 1440, height: 800))
  static let studio = Display(
    id: UUID(), name: "Studio Display", frame: CGRect(x: 1440, y: 0, width: 2560, height: 1440),
    visibleFrame: CGRect(x: 1440, y: 25, width: 2560, height: 1415))

  static func saved(on display: Display, _ frame: CGRect) -> WindowFrame {
    WindowFrame(
      display: TargetDisplay(id: display.id, name: display.name),
      displaySize: .init(width: display.frame.width, height: display.frame.height),
      x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
  }

  static let onStudio = saved(on: studio, CGRect(x: 1280, y: 25, width: 1280, height: 1390))

  @Test(arguments: [
    // On the saved display: the saved offset, unscaled.
    (onStudio, nil, [builtIn, studio], CGRect(x: 2720, y: 25, width: 1280, height: 1390)),
    // The saved display moved in the arrangement keeps the offset.
    (
      onStudio, nil,
      [
        builtIn,
        Display(
          id: studio.id, name: studio.name,
          frame: CGRect(x: -2560, y: -500, width: 2560, height: 1440),
          visibleFrame: CGRect(x: -2560, y: -475, width: 2560, height: 1415)),
      ],
      CGRect(x: -1280, y: -475, width: 1280, height: 1390)
    ),
    // The saved display is missing: the main display, scaled, then kept under the menu bar.
    (onStudio, nil, [builtIn], CGRect(x: 720, y: 25, width: 720, height: 781.875)),
    // The group's target display wins over the saved display, scaled the same way.
    (
      onStudio, TargetDisplay(id: builtIn.id, name: builtIn.name), [builtIn, studio],
      CGRect(x: 720, y: 25, width: 720, height: 781.875)
    ),
    // A target display that isn't connected falls back to the saved display.
    (
      onStudio, TargetDisplay(id: UUID(), name: "Acme Monitor"), [builtIn, studio],
      CGRect(x: 2720, y: 25, width: 1280, height: 1390)
    ),
    // A window larger than the visible frame is moved, then shrunk, to lie inside it.
    (
      saved(on: builtIn, CGRect(x: 0, y: 0, width: 1440, height: 900)), nil, [builtIn, studio],
      CGRect(x: 0, y: 25, width: 1440, height: 800)
    ),
    // A larger display never scales the window up.
    (
      saved(on: builtIn, CGRect(x: 100, y: 50, width: 800, height: 600)), nil, [studio],
      CGRect(x: 1540, y: 50, width: 800, height: 600)
    ),
    // Another display of the saved display's size keeps the size and offset (#137).
    (
      saved(
        on: Display(
          id: UUID(), name: "Old Studio", frame: CGRect(x: 0, y: 0, width: 2560, height: 1440),
          visibleFrame: CGRect(x: 0, y: 25, width: 2560, height: 1415)),
        CGRect(x: 1280, y: 25, width: 1280, height: 1390)),
      nil, [studio], CGRect(x: 2720, y: 25, width: 1280, height: 1390)
    ),
  ])
  func `a saved frame is placed on its display, or scaled down onto another`(
    saved: WindowFrame, target: TargetDisplay?, displays: [Display], expected: CGRect
  ) {
    #expect(
      WindowLayout.placement(
        saved: saved, currentSize: CGSize(width: 500, height: 400), target: target,
        displays: displays) == expected)
  }

  @Test(arguments: [
    (CGSize(width: 1000, height: 700), CGRect(x: 220, y: 75, width: 1000, height: 700)),
    (CGSize(width: 2000, height: 1000), CGRect(x: 0, y: 65, width: 1440, height: 720)),
  ])
  func `with no saved frame, a target display centres the window, scaled down to fit`(
    size: CGSize, expected: CGRect
  ) {
    #expect(
      WindowLayout.placement(
        saved: nil, currentSize: size,
        target: TargetDisplay(id: Self.builtIn.id, name: Self.builtIn.name),
        displays: [Self.builtIn, Self.studio]) == expected)
  }

  @Test func `with no saved frame, a target that isn't connected centres on the main display`() {
    #expect(
      WindowLayout.placement(
        saved: nil, currentSize: CGSize(width: 1000, height: 700),
        target: TargetDisplay(id: UUID(), name: "Acme Monitor"),
        displays: [Self.builtIn, Self.studio])
        == CGRect(x: 220, y: 75, width: 1000, height: 700))
  }

  @Test func `with no saved frame and no target display, nothing is placed`() {
    #expect(
      WindowLayout.placement(
        saved: nil, currentSize: CGSize(width: 1000, height: 700), target: nil,
        displays: [Self.builtIn, Self.studio]) == nil)
  }

  static let onStudioFrame = CGRect(x: 1540, y: 25, width: 1280, height: 1390)

  @Test(arguments: [
    (true, false, onStudioFrame, CapturedWindow.fullScreen(title: "Notes")),
    (false, true, onStudioFrame, .minimized(title: "Notes")),
    (
      false, false, onStudioFrame,
      .shown(
        title: "Notes", frame: saved(on: studio, CGRect(x: 100, y: 25, width: 1280, height: 1390)))
    ),
    // On no connected display.
    (false, false, CGRect(x: 9000, y: 9000, width: 1280, height: 1390), .none),
  ])
  func `only a front window that is neither full screen nor minimized has a frame`(
    fullScreen: Bool, minimized: Bool, frame: CGRect, expected: CapturedWindow
  ) {
    #expect(
      WindowLayout.capturedWindow(
        title: "Notes", fullScreen: fullScreen, minimized: minimized, frame: frame,
        displays: [Self.builtIn, Self.studio]) == expected)
  }

  @Test func `the picker lists each connected display by name`() {
    let choices = Display.pickerChoices(target: nil, connected: [Self.builtIn, Self.studio])

    #expect(choices.map(\.label) == ["Built-in Retina Display", "Studio Display"])
    #expect(choices.map(\.display.id) == [Self.builtIn.id, Self.studio.id])
  }

  @Test func `two connected displays with one name are numbered in screen order`() {
    let left = Display(
      id: UUID(), name: "Studio Display", frame: Self.studio.frame,
      visibleFrame: Self.studio.visibleFrame)

    let choices = Display.pickerChoices(
      target: nil, connected: [Self.builtIn, Self.studio, left])

    #expect(
      choices.map(\.label) == ["Built-in Retina Display", "Studio Display 1", "Studio Display 2"])
    // The saved name is the display's own, without the number.
    #expect(choices.map(\.display.name) == [Self.builtIn.name, "Studio Display", "Studio Display"])
  }

  @Test func `a target that isn't connected is listed last with its saved name`() {
    let gone = TargetDisplay(id: UUID(), name: "Acme Monitor")

    let choices = Display.pickerChoices(target: gone, connected: [Self.builtIn])

    #expect(choices.map(\.label) == ["Built-in Retina Display", "Acme Monitor (Not Connected)"])
    #expect(choices.last?.display == gone)
  }

  @Test func `a connected target is listed once, under its current name`() {
    let renamed = TargetDisplay(id: Self.studio.id, name: "Old Name")

    let choices = Display.pickerChoices(target: renamed, connected: [Self.builtIn, Self.studio])

    #expect(choices.map(\.label) == ["Built-in Retina Display", "Studio Display"])
  }

  @Test(arguments: [
    (CGRect(x: 0, y: 0, width: 1440, height: 900), CGRect(x: 0, y: 0, width: 1440, height: 900)),
    (CGRect(x: 0, y: 75, width: 1440, height: 800), CGRect(x: 0, y: 25, width: 1440, height: 800)),
    (
      CGRect(x: -1920, y: 900, width: 1920, height: 1080),
      CGRect(x: -1920, y: -1080, width: 1920, height: 1080)
    ),
  ])
  func `a screen frame flips to top-left coordinates against the primary screen`(
    appKit: CGRect, expected: CGRect
  ) {
    #expect(WindowLayout.flipped(appKit, primaryHeight: 900) == expected)
  }

  @Test func `only a window the app didn't have before the open is placed`() {
    // Elements made apart for one process are equal: the set read before the open finds the same
    // window read after it.
    let old = AXUIElementCreateApplication(1)
    let new = AXUIElementCreateApplication(2)
    let newer = AXUIElementCreateApplication(3)
    let shown: Set = [AXUIElementCreateApplication(1)]
    let newFront = { (front: AXUIElement?, windows: [AXUIElement], shown: Set<AXUIElement>) in
      WindowLayout.newFront(
        front, windows: windows, shown: shown, opens: [], passingOverOtherFiles: true
      ) { _ in nil }
    }
    #expect(newFront(nil, [], shown) == nil)
    #expect(newFront(old, [old], shown) == nil)
    #expect(newFront(new, [new, old], shown) == new)
    // A document already open came to the front after the new one opened.
    #expect(newFront(old, [old, newer, new], shown) == newer)
    #expect(newFront(old, [old], []) == old)
  }

  @Test(
    arguments: [
      // The document's window behind a window restored from the last session.
      (["file:///Users/a/Old.txt", "file:///Users/a/Notes.txt"], true, 1),
      // Only the restored window has shown yet: wait, then place it once the 10 s run out.
      (["file:///Users/a/Old.txt"], true, nil),
      (["file:///Users/a/Old.txt"], false, 0),
      // A window that names no file, as Electron apps give, can't be told apart.
      (["file:///Users/a/Old.txt", ""], true, 1),
      // A page is never judged a restored file.
      (["https://example.com/", "file:///Users/a/Notes.txt"], true, 1),
      // Decoded, and inside a listed folder.
      (["file:///Users/a/Report%202.txt"], true, 0),
      (["file:///Users/a/Project/Sources/main.swift"], true, 0),
      (["file:///Users/a/Project2/main.swift"], true, nil),
    ] as [([String?], Bool, Int?)])
  func `a window showing a file the item doesn't open is passed over until the wait runs out`(
    documents: [String?], passingOverOtherFiles: Bool, expected: Int?
  ) {
    let windows = documents.indices.map { AXUIElementCreateApplication(pid_t($0 + 1)) }
    let opens = [
      URL(fileURLWithPath: "/Users/a/Notes.txt"), URL(fileURLWithPath: "/Users/a/Report 2.txt"),
      URL(fileURLWithPath: "/Users/a/Project/", isDirectory: true),
      URL(string: "https://example.com/")!,
    ]
    let placed = WindowLayout.newFront(
      windows.first, windows: windows, shown: [], opens: opens,
      passingOverOtherFiles: passingOverOtherFiles
    ) { documents[windows.firstIndex(of: $0)!] }
    #expect(placed == expected.map { windows[$0] })
  }

  @Test func `an item that opens no file places the front window whatever it shows`() {
    let window = AXUIElementCreateApplication(1)
    #expect(
      WindowLayout.newFront(
        window, windows: [window], shown: [], opens: [URL(string: "https://example.com/")!],
        passingOverOtherFiles: true
      ) { _ in "file:///Users/a/Old.txt" } == window)
  }

  @Test func `a file is matched through a symlink in its path`() throws {
    // The temporary directory is under /var, a symlink to /private/var; resolving needs the file.
    let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).txt")
    try Data().write(to: file)
    defer { try? FileManager.default.removeItem(at: file) }
    let window = AXUIElementCreateApplication(1)
    #expect(
      WindowLayout.newFront(
        window, windows: [window], shown: [], opens: [file], passingOverOtherFiles: true
      ) { _ in "file:///private" + file.path(percentEncoded: true) } == window)
  }
}
