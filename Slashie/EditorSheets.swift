import SwiftUI

/// The editor's sheets and its group delete dialog. The hub window presents them, not the editor:
/// selecting another workspace replaces the editor, which would take its sheet along. Each finds
/// the workspace it was opened for by the item or group it was opened on.
struct EditorSheets: ViewModifier {
  @Bindable var hub: Hub

  func body(content: Content) -> some View {
    content
      .sheet(item: $hub.editingApp) { item in
        if case .app(let app) = item.kind {
          AppItemSheet(app: app) { hub.saveApp($0, to: item.id) }
        }
      }
      .sheet(
        isPresented: Binding(
          get: { hub.addingTabTo != nil }, set: { if !$0 { hub.addingTabTo = nil } })
      ) {
        if let group = hub.addingTabTo {
          TabSheet { hub.add([Item(kind: .tab($0))], to: group) }
        }
      }
      .confirmationDialog(
        // Verbatim: a group name never goes through a localized string, which reads Markdown.
        Text(verbatim: "Delete “\(hub.pendingGroupDeletion?.name ?? "")”?"),
        isPresented: Binding(
          get: { hub.pendingGroupDeletion != nil },
          set: { if !$0 { hub.pendingGroupDeletion = nil } }),
        presenting: hub.pendingGroupDeletion
      ) { group in
        Button("Delete Group", role: .destructive) { hub.deleteGroup(group.id) }
      } message: { group in
        Text(verbatim: "Its items move to “\(hub.heir(of: group.id)?.name ?? "")”.")
      }
  }
}
