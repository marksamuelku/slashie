import SwiftUI
import Testing

@testable import Slashie

/// The field in a window that is never shown, driven through its field editor.
@MainActor private final class HostedURLField {
  private(set) var text = ""
  private(set) var submitted: [String] = []
  let window = NSWindow(
    contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: .titled,
    backing: .buffered, defer: false)

  init() {
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: view)
    window.layoutIfNeeded()
  }

  private var view: URLField {
    URLField(
      text: Binding(get: { self.text }, set: { self.text = $0 }), placeholder: "example.com/board",
      submit: { self.submitted.append(self.text) })
  }

  func redraw() throws {
    let host = try #require(window.contentView as? NSHostingView<URLField>)
    host.rootView = view
    window.layoutIfNeeded()
  }

  func field() throws -> NSTextField {
    func field(in view: NSView) -> NSTextField? {
      (view as? NSTextField) ?? view.subviews.lazy.compactMap(field).first
    }
    let content = try #require(window.contentView)
    return try #require(field(in: content))
  }

  func edit() throws -> NSTextView {
    window.makeFirstResponder(try field())
    return try #require(window.firstResponder as? NSTextView)
  }
}

@MainActor struct URLFieldTests {
  @Test(arguments: ["", "https://example.com/board\n", "https://example.com/\nboard"])
  func `the URL field is one line of its own font tall`(pasted: String) throws {
    let url = HostedURLField()
    try url.edit().insertText(pasted, replacementRange: NSRange(location: 0, length: 0))

    url.window.layoutIfNeeded()

    #expect(try url.field().frame.height == 24)
    #expect(TabItem.validatedURL(url.text) == TabItem.validatedURL(pasted))
  }

  @Test func `Return submits the typed address and keeps the field focused`() throws {
    let url = HostedURLField()
    let editor = try url.edit()
    editor.insertText("example.com", replacementRange: NSRange(location: 0, length: 0))

    editor.doCommand(by: #selector(NSResponder.insertNewline))

    #expect(url.submitted == ["example.com"])
    #expect(url.window.firstResponder === editor)
  }

  @Test func `an undo and a redo report the address the URL field shows`() throws {
    let url = HostedURLField()
    let editor = try url.edit()
    editor.insertText("example.com", replacementRange: NSRange(location: 0, length: 0))

    editor.undoManager?.undo()
    #expect(try url.field().stringValue == "")
    #expect(url.text == "")

    editor.undoManager?.redo()
    #expect(try url.field().stringValue == "example.com")
    #expect(url.text == "example.com")
  }

  @Test func `leaving the URL field submits nothing`() throws {
    let url = HostedURLField()
    try url.edit().insertText("example.com", replacementRange: NSRange(location: 0, length: 0))

    url.window.makeFirstResponder(nil)

    #expect(url.text == "example.com")
    #expect(url.submitted.isEmpty)
  }

  @Test func `a redraw keeps an input method's composition in the URL field`() throws {
    let url = HostedURLField()
    let editor = try url.edit()
    editor.setMarkedText(
      "k", selectedRange: NSRange(location: 1, length: 0),
      replacementRange: NSRange(location: 0, length: 0))

    try url.redraw()

    #expect(editor.hasMarkedText())
  }

  @Test func `text replacement is off in the URL field and back on once focus leaves`() throws {
    let url = HostedURLField()
    let editor = try url.edit()
    #expect(!editor.isAutomaticTextReplacementEnabled)

    editor.doCommand(by: #selector(NSResponder.insertNewline))
    #expect(!editor.isAutomaticTextReplacementEnabled)

    // The window's other AppKit fields edit in this same editor.
    url.window.makeFirstResponder(nil)
    #expect(
      editor.isAutomaticTextReplacementEnabled == NSSpellChecker.isAutomaticTextReplacementEnabled)
  }
}
