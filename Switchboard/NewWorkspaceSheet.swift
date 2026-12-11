import SwiftUI

struct NewWorkspaceSheet: View {
  let hub: Hub

  @State private var name = ""
  @State private var icon = Workspace.icons[0]
  @State private var apps: [AppItem] = []
  @State private var nameError: Workspace.NameError?
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      VStack(alignment: .leading, spacing: 4) {
        Text("New Workspace").font(.headlineMd)
        Text("Name the workspace and pick the apps it opens. You can add tabs next.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      }

      HStack(alignment: .top, spacing: 12) {
        IconPicker(icon: $icon, size: 40)
        VStack(alignment: .leading, spacing: 4) {
          TextField("Workspace Name", text: $name, prompt: Text("Workspace Name"))
            .textFieldStyle(.roundedBorder)
            .onChange(of: name) { nameError = nil }
          if let nameError {
            Label(nameError.message, systemImage: "exclamationmark.circle")
              .font(.bodySm)
              .foregroundStyle(Color(.error))
          }
        }
      }

      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Apps").font(.titleMd)
          Text("\(apps.count) selected").font(.monoSm).foregroundStyle(Color(.onSurfaceVariant))
          Spacer()
          Button("Add App", systemImage: "plus") {
            apps += AppItem.chooseFromApplications().filter { new in
              !apps.contains { $0.url == new.url }
            }
          }
        }
        ForEach(apps, id: \.url) { app in
          HStack(spacing: 8) {
            AppIcon(url: app.url, size: 20)
            Text(app.name)
            Spacer()
            Button("Remove \(app.name)", systemImage: "trash") {
              apps.removeAll { $0.url == app.url }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .help("Remove")
          }
        }
      }

      HStack {
        Text("Saved on this Mac.").font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button("Create Workspace", action: create)
          .buttonStyle(PrimaryButtonStyle())
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(24)
    .frame(width: 560)
    .background(Color(.neutralBg))
  }

  private func create() {
    switch Workspace.validatedName(name, excluding: nil, among: hub.store.workspaces) {
    case .success(let name):
      hub.add(Workspace(name: name, icon: icon, items: apps.map { Item(kind: .app($0)) }))
      dismiss()
    case .failure(let error):
      nameError = error
    }
  }
}
