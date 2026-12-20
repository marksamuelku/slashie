import SwiftUI
import Testing

@testable import Slashie

struct WorkspaceEditorTests {
  @Test func `the subtitle counts launch groups only with two or more`() throws {
    let notes = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    let board = Item(
      kind: .tab(TabItem(title: "Board", url: try #require(URL(string: "https://e.com/board")))))
    var workspace = Workspace(
      name: "Acme", icon: "briefcase", groups: [LaunchGroup(items: [notes, board])])

    #expect(WorkspaceEditor.subtitle(workspace) == "1 app · 1 tab")

    workspace.groups += [LaunchGroup(name: "Group 2"), LaunchGroup(name: "Group 3")]
    #expect(WorkspaceEditor.subtitle(workspace) == "1 app · 1 tab · 3 launch groups")
  }

  @Test(arguments: [(999.0, 2), (1000.0, 4)])
  func `setting cards go two to a row below 1000 pt`(width: Double, expected: Int) {
    #expect(WorkspaceEditor.settingColumns(width: width) == expected)
  }

  @Test(arguments: [(1, 1400.0, 1), (2, 999.0, 1), (2, 1000.0, 2)])
  func `group cards go two to a row from 1000 pt, and one group fills the row`(
    groups: Int, width: Double, expected: Int
  ) {
    #expect(WorkspaceEditor.groupColumns(groups: groups, width: width) == expected)
  }

  @MainActor @Test
  func `a name being composed as its workspace is deleted doesn't become the next one's`() throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    let hub = Hub(
      store: WorkspaceStore(fileURL: folder.appending(path: "workspaces.json")),
      settings: AppSettings(fileURL: folder.appending(path: "settings.json"), workspaces: []))
    let acme = Workspace(name: "Acme", icon: "briefcase")
    hub.add(acme)
    hub.add(Workspace(name: "Globex", icon: "briefcase"))
    hub.selection = acme.id
    let host = NSHostingView(
      rootView: WorkspaceEditor(workspace: hub.binding(for: acme), hub: hub))
    let window = NSWindow(
      contentRect: CGRect(x: 0, y: 0, width: 800, height: 600), styleMask: .titled,
      backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.layoutIfNeeded()
    func nameField(in view: NSView) -> NSTextField? {
      if let field = view as? NSTextField, field.stringValue == "Acme", field.isEditable {
        return field
      }
      return view.subviews.lazy.compactMap(nameField).first
    }
    window.makeFirstResponder(try #require(nameField(in: host)))
    let editor = try #require(window.firstResponder as? NSTextView)
    editor.setMarkedText(
      "k", selectedRange: NSRange(location: 1, length: 0),
      replacementRange: NSRange(location: 4, length: 0))

    // The editor fades out after a delete, so its field loses focus while still on screen.
    hub.delete(acme)
    window.makeFirstResponder(nil)

    #expect(hub.nameDraft == "Globex")
    #expect(hub.store.workspaces.map(\.name) == ["Globex"])
  }
}
