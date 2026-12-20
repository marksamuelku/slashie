import SwiftUI
import Testing

@testable import Slashie

/// The field in a window that is never shown, driven through its field editor.
@MainActor private final class HostedField {
  private(set) var name: String
  private(set) var commits: [String] = []
  private(set) var cancels = 0
  let window = NSWindow(
    contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: .titled,
    backing: .buffered, defer: false)

  init(name: String) {
    self.name = name
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: view)
    window.layoutIfNeeded()
  }

  private var view: NameField {
    NameField(
      name: Binding(get: { self.name }, set: { self.name = $0 }), font: .workspaceName,
      placeholder: "Workspace Name", commit: { self.commits.append(self.name) },
      cancel: { self.cancels += 1 })
  }

  func redraw() throws {
    let host = try #require(window.contentView as? NSHostingView<NameField>)
    host.rootView = view
    window.layoutIfNeeded()
  }

  func textField() throws -> NSTextField {
    func field(in view: NSView) -> NSTextField? {
      (view as? NSTextField) ?? view.subviews.lazy.compactMap(field).first
    }
    let content = try #require(window.contentView)
    return try #require(field(in: content))
  }

  func edit() throws -> NSTextView {
    window.makeFirstResponder(try textField())
    return try #require(window.firstResponder as? NSTextView)
  }
}

@MainActor @Test func `Return saves the typed workspace name and keeps the field focused`() throws {
  let field = HostedField(name: "Client A")
  let editor = try field.edit()

  editor.insertText("Client B", replacementRange: NSRange(location: 0, length: 8))
  #expect(field.name == "Client B")
  #expect(field.commits.isEmpty)

  editor.doCommand(by: #selector(NSResponder.insertNewline))
  #expect(field.commits == ["Client B"])
  #expect(field.window.firstResponder === editor)
  #expect(editor.selectedRange() == NSRange(location: 0, length: 8))
}

@MainActor @Test func `leaving the field saves the typed workspace name`() throws {
  let field = HostedField(name: "Client A")
  try field.edit().insertText("Client B", replacementRange: NSRange(location: 0, length: 8))

  field.window.makeFirstResponder(nil)
  #expect(field.commits == ["Client B"])
}

@MainActor @Test func `leaving the field after an undo saves the text it shows`() throws {
  let field = HostedField(name: "Client A")
  let editor = try field.edit()
  editor.insertText("Client B", replacementRange: NSRange(location: 0, length: 8))

  editor.undoManager?.undo()
  field.window.makeFirstResponder(nil)
  #expect(field.commits == ["Client A"])
}

@MainActor @Test func `leaving the field during a composition saves the composed name`() throws {
  let field = HostedField(name: "Acme")
  try field.edit().setMarkedText(
    "か", selectedRange: NSRange(location: 1, length: 0),
    replacementRange: NSRange(location: 4, length: 0))

  field.window.makeFirstResponder(nil)
  #expect(field.commits == ["Acmeか"])
}

@MainActor @Test func `a redraw keeps an input method's composition`() throws {
  let field = HostedField(name: "Acme")
  let editor = try field.edit()
  editor.setMarkedText(
    "k", selectedRange: NSRange(location: 1, length: 0),
    replacementRange: NSRange(location: 4, length: 0))

  try field.redraw()
  #expect(editor.hasMarkedText())
  editor.insertText("か", replacementRange: NSRange(location: NSNotFound, length: 0))
  #expect(field.name == "Acmeか")
}

@MainActor @Test(arguments: ["Client A", "Client\nA"])
func `the workspace name is one line of its own font tall`(name: String) throws {
  #expect(try HostedField(name: name).textField().frame.height == 32)
}

@MainActor @Test func `Esc cancels without saving and keeps the field focused`() throws {
  let field = HostedField(name: "Client A")
  let editor = try field.edit()

  editor.doCommand(by: #selector(NSResponder.cancelOperation))
  #expect(field.cancels == 1)
  #expect(field.commits.isEmpty)
  #expect(field.window.firstResponder === editor)
}
