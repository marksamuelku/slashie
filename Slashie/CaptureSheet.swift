import SwiftUI

/// Capture Current Session: the running apps, checked or not, saved into a new or an existing
/// workspace.
struct CaptureSheet: View {
  let hub: Hub

  @State private var saveTo: Workspace.ID?
  /// Nil while the session is being read.
  @State private var rows: [Row]?
  @State private var name = ""
  /// The group picked in an existing workspace; nil is its first.
  @State private var group: LaunchGroup.ID?
  @State private var savesFrames = true
  /// The name last refused, on one line, and why. Its error shows while the field still holds it.
  @State private var refusal: (name: String, error: Workspace.NameError)?
  @Environment(\.dismiss) private var dismiss

  private struct Row {
    let app: CapturedApp
    var isChecked: Bool
  }

  init(hub: Hub, saveTo: Workspace.ID?) {
    self.hub = hub
    _saveTo = State(initialValue: saveTo)
  }

  private var picked: Workspace? { hub.store.workspaces.first { $0.id == saveTo } }

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      HStack {
        Label("Capture Current Session", systemImage: "camera.viewfinder").font(.headlineMd)
        Spacer()
        Button("Rescan Windows", systemImage: "arrow.clockwise") { Task { await scan() } }
          .buttonStyle(SecondaryButtonStyle())
          .disabled(rows == nil)
      }

      destination

      VStack(alignment: .leading, spacing: 8) {
        HStack(alignment: .firstTextBaseline) {
          Text("Apps").font(.titleLg)
          if let rows {
            Text("\(rows.filter(\.isChecked).count) of \(rows.count) selected")
              .font(.monoSm)
              .foregroundStyle(Color(.onSurfaceVariant))
          }
        }
        apps
      }

      Toggle("Save window positions", isOn: $savesFrames)
        .toggleStyle(.checkbox)

      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button(saveTo == nil ? "Create Workspace" : "Update Workspace", action: save)
          .buttonStyle(PrimaryButtonStyle())
          .keyboardShortcut(.defaultAction)
          .disabled(
            rows?.contains(where: \.isChecked) != true
              || (saveTo == nil && refusal?.name == name))
      }
    }
    .padding(24)
    .frame(width: 672)
    .background(Color(.neutralBg))
    .task { await scan() }
  }

  @ViewBuilder private var destination: some View {
    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
      GridRow {
        Text("Save To").font(.labelLg)
        Picker("Save To", selection: $saveTo) {
          Text("New Workspace").tag(Workspace.ID?.none)
          Divider()
          ForEach(hub.store.workspaces) { Text(verbatim: $0.name).tag(Optional($0.id)) }
        }
        .labelsHidden()
        .onChange(of: saveTo) {
          group = nil
          hub.capture?.saveTo = saveTo
        }
      }
      if let picked {
        if picked.groups.count > 1 {
          GridRow {
            Text("Group").font(.labelLg)
            Picker("Group", selection: $group) {
              ForEach(picked.groups) { group in
                Text(verbatim: group.name)
                  .tag(group.id == picked.groups[0].id ? nil : Optional(group.id))
              }
            }
            .labelsHidden()
          }
        }
      } else {
        GridRow(alignment: .firstTextBaseline) {
          Text("Name").font(.labelLg)
          VStack(alignment: .leading, spacing: 4) {
            TextField("Name", text: $name, prompt: Text("Workspace Name"))
              .textFieldStyle(.roundedBorder)
              .labelsHidden()
            if let refusal, refusal.name == name {
              Label(refusal.error.message, systemImage: "exclamationmark.circle")
                .font(.bodySm)
                .foregroundStyle(Color(.error))
            }
          }
        }
      }
    }
  }

  @ViewBuilder private var apps: some View {
    if let rows {
      if rows.isEmpty {
        Text("No other apps are open.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      } else {
        ScrollView {
          VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
              if index > 0 { Color(.outlineVariant).frame(height: 1) }
              self.row(row, at: index)
            }
          }
        }
        .frame(maxHeight: 320)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
      }
    } else {
      ProgressView().controlSize(.small)
    }
  }

  private func row(_ row: Row, at index: Int) -> some View {
    let app = row.app
    return HStack(spacing: 8) {
      AppIcon(url: app.url, size: 24)
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: app.name).font(.titleMd).lineLimit(1)
        if let title = app.window.title, !title.isEmpty {
          Text(verbatim: title)
            .font(.bodySm)
            .foregroundStyle(Color(.onSurfaceVariant))
            .lineLimit(1)
        }
      }
      Spacer(minLength: 12)
      if picked?.lists(app.url) == true {
        Text("In workspace").font(.bodySm).foregroundStyle(Color(.primary))
      }
      Text(verbatim: app.window.position)
        .font(.monoSm)
        .foregroundStyle(Color(.onSurfaceVariant))
        .lineLimit(1)
      Toggle(
        app.name, isOn: Binding(get: { row.isChecked }, set: { rows?[index].isChecked = $0 })
      )
      .toggleStyle(.checkbox)
      .labelsHidden()
    }
    .padding(12)
  }

  /// Reads the session again, every checkbox back at its default.
  private func scan() async {
    savesFrames = true
    rows = nil
    rows = await CapturedApp.readSession().map { Row(app: $0, isChecked: $0.isCheckedByDefault) }
  }

  private func save() {
    let checked = (rows ?? []).filter(\.isChecked).map(\.app)
    if let picked {
      hub.addCapture(
        checked, to: picked.id, group: group ?? picked.groups[0].id, savesFrames: savesFrames)
      return dismiss()
    }
    switch Workspace.validatedName(name, excluding: nil, among: hub.store.workspaces) {
    case .success(let name):
      hub.add(Workspace(name: name, capturing: checked, savesFrames: savesFrames))
      dismiss()
    case .failure(let error):
      // The field shows only a name's first line, so the error would seem to refuse that line.
      name = name.oneLine
      refusal = (name, error)
    }
  }
}
