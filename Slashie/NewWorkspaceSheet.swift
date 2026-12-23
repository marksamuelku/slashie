import SwiftUI

struct NewWorkspaceSheet: View {
  let hub: Hub

  @State private var name = ""
  @State private var icon = Workspace.icons[0].symbol
  @State private var iconColor: IconColor?
  @State private var apps: [AppItem] = []
  /// The name last refused, on one line, and why. Its error shows while the field still holds it.
  @State private var refusal: (name: String, error: Workspace.NameError)?
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 4) {
        Text("New Workspace").font(.title2).bold()
        Text("Name the workspace and pick the apps it opens. You can add tabs next.")
          .foregroundStyle(.secondaryText)
      }

      HStack(alignment: .top, spacing: 12) {
        IconPicker(icon: $icon, color: $iconColor, size: 52)
        VStack(alignment: .leading, spacing: 4) {
          VStack(alignment: .leading, spacing: 4) {
            Text("Workspace Name").font(.callout).foregroundStyle(.secondaryText)
            // A rounded field ignores the control size and grows only with its font.
            TextField("Workspace Name", text: $name, prompt: Text("Workspace Name"))
              .textFieldStyle(.roundedBorder)
              .font(.title3.weight(.regular))
              .labelsHidden()
          }
          // The field's bottom lines up with the icon tile's.
          .frame(minHeight: 52, alignment: .bottom)
          if let refusal, refusal.name == name {
            Label(refusal.error.message, systemImage: "exclamationmark.circle")
              .font(.callout)
              .labelStyle(.error)
          }
        }
      }

      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Apps").font(.headline)
          Spacer()
          Button("Add App…", systemImage: "plus") {
            apps += AppItem.chooseFromApplications(excluding: apps)
          }
          .buttonStyle(.bordered)
        }
        if !apps.isEmpty {
          GroupBox {
            ScrollViewReader { proxy in
              ScrollView { appRows }
                // Any taller and the buttons under it run off a small screen.
                .frame(maxHeight: 250)
                .fixedSize(horizontal: false, vertical: true)
                .onChange(of: apps) { old, new in
                  guard new.count > old.count, let last = new.last else { return }
                  proxy.scrollTo(last.url)
                }
            }
          }
        }
      }

      HStack {
        Text("Saved on this Mac.").font(.callout).foregroundStyle(.secondaryText)
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button("Create Workspace", action: create)
          .buttonStyle(.borderedProminent)
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(20)
    .frame(width: 520)
  }

  private var appRows: some View {
    VStack(spacing: 0) {
      ForEach(Array(apps.enumerated()), id: \.element.url) { index, app in
        // One view per app: scrolling to an app stops at the first view with its id.
        VStack(spacing: 0) {
          if index > 0 { Divider() }
          HStack(spacing: 10) {
            AppIcon(url: app.url, size: 28)
            Text(app.name).lineLimit(1)
            Spacer(minLength: 12)
            Button("Remove") { apps.removeAll { $0.url == app.url } }
              .buttonStyle(.borderless)
              .foregroundStyle(.secondaryText)
              .accessibilityLabel("Remove \(app.name)")
          }
          .frame(minHeight: 44)
        }
      }
    }
    // The box's own inset is about 5 pt; the mockup draws rows and dividers 15 pt in.
    .padding(.horizontal, 10)
  }

  private func create() {
    switch Workspace.validatedName(name, excluding: nil, among: hub.store.workspaces) {
    case .success(let name):
      hub.create(
        Workspace(
          name: name, icon: icon, iconColor: iconColor,
          groups: [LaunchGroup(items: apps.map { Item(kind: .app($0)) })]))
      dismiss()
    case .failure(let error):
      // The field shows only a name's first line, so the error would seem to refuse that line.
      name = name.oneLine
      refusal = (name, error)
    }
  }
}
