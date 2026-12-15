import SwiftUI

/// Capture Current Session: the running apps and one browser profile's tabs, checked or not,
/// saved into a new or an existing workspace.
struct CaptureSheet: View {
  let hub: Hub

  @State private var saveTo: Workspace.ID?
  @State private var capture: SessionCapture
  @State private var name = ""
  /// The group picked in an existing workspace; nil is its first.
  @State private var group: LaunchGroup.ID?
  /// The name last refused, on one line, and why. Its error shows while the field still holds it.
  @State private var refusal: (name: String, error: Workspace.NameError)?
  @Environment(\.dismiss) private var dismiss

  init(hub: Hub, saveTo: Workspace.ID?) {
    self.hub = hub
    _saveTo = State(initialValue: saveTo)
    _capture = State(
      initialValue: SessionCapture(savingTo: hub.store.workspaces.first { $0.id == saveTo }))
  }

  private var picked: Workspace? { hub.store.workspaces.first { $0.id == saveTo } }

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      HStack {
        Label("Capture Current Session", systemImage: "camera.viewfinder").font(.headlineMd)
        Spacer()
        Button("Rescan Windows", systemImage: "arrow.clockwise") { Task { await capture.scan() } }
          .buttonStyle(SecondaryButtonStyle())
          .disabled(capture.rows == nil || capture.session == nil)
      }

      ScrollView {
        VStack(alignment: .leading, spacing: 24) {
          destination

          VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
              Text("Apps").font(.titleLg)
              if let rows = capture.rows {
                Text("\(rows.filter(\.isChecked).count) of \(rows.count) selected")
                  .font(.monoSm)
                  .foregroundStyle(Color(.onSurfaceVariant))
              }
            }
            apps
          }

          VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
              Text("Tabs").font(.titleLg)
              Spacer()
              if capture.session != nil { profilePicker }
            }
            tabsList
          }

          Toggle("Save window positions", isOn: $capture.savesFrames)
            .toggleStyle(.checkbox)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }

      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button(saveTo == nil ? "Create Workspace" : "Update Workspace", action: save)
          .buttonStyle(PrimaryButtonStyle())
          .keyboardShortcut(.defaultAction)
          .disabled(!capture.canSave || (saveTo == nil && refusal?.name == name))
      }
    }
    .padding(24)
    // A fixed height, the hub's smallest: a sheet that grew after the scan stayed where it was
    // presented and ran off the bottom of a 13-inch screen, buttons and all.
    .frame(width: 672, height: 520)
    .background(Color(.neutralBg))
    .task { await capture.scan() }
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
          capture.savingTo = picked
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
    if let rows = capture.rows {
      if rows.isEmpty {
        Text("No other apps are open.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      } else {
        list {
          ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
            if index > 0 { Color(.outlineVariant).frame(height: 1) }
            self.row(row, at: index)
          }
        }
      }
    } else {
      ProgressView().controlSize(.small)
    }
  }

  private func row(_ row: SessionCapture.Row, at index: Int) -> some View {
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
        app.name,
        isOn: Binding(get: { row.isChecked }, set: { capture.rows?[index].isChecked = $0 })
      )
      .toggleStyle(.checkbox)
      .labelsHidden()
    }
    .padding(12)
  }

  private func list(@ViewBuilder rows: () -> some View) -> some View {
    VStack(spacing: 0) { rows() }
      .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
      .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
  }

  /// Fixed to the workspace's own profile when it has one: a workspace has one profile, and
  /// changing it would move its saved tabs to another.
  private var profilePicker: some View {
    Picker("Profile", selection: $capture.profile) {
      Text("None").tag(BrowserTarget?.none)
      ForEach(capture.session?.profiles ?? [], id: \.target) { open in
        Text(verbatim: open.target.label(among: capture.browsers)).tag(Optional(open.target))
      }
      if let fixed = picked?.browserProfile,
        capture.session?.profiles.contains(where: { $0.target == fixed }) != true
      {
        Text(verbatim: fixed.label(among: capture.browsers)).tag(Optional(fixed))
      }
    }
    .labelsHidden()
    .fixedSize()
    .disabled(picked?.browserProfile != nil)
  }

  @ViewBuilder private var tabsList: some View {
    if let session = capture.session {
      let profile = capture.profile
      if profile == .safari {
        Text("Slashie can’t read Safari’s tabs. Add them in the workspace editor.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      } else {
        if let open = session.profiles.first(where: { $0.target == profile }) {
          if let tabs = open.tabs {
            let listings = TabListing.listings(tabs, savingTo: picked)
            list {
              ForEach(Array(zip(tabs, listings).enumerated()), id: \.offset) { index, tab in
                if index > 0 { Color(.outlineVariant).frame(height: 1) }
                tabRow(tab.0, listing: tab.1, at: index)
              }
            }
          } else {
            warning(
              "Slashie isn’t allowed to read \(open.browser.rawValue)’s tabs. Turn it on in System Settings › Privacy & Security › Automation."
            )
          }
        } else if let profile, case .chromium(let browser, _) = profile,
          !session.notes.contains(where: { $0.browser == browser })
        {
          Text(verbatim: "No window of \(profile.label(among: capture.browsers)) is open.")
            .font(.bodySm)
            .foregroundStyle(Color(.onSurfaceVariant))
        } else if profile == nil, session.profiles.isEmpty, session.notes.isEmpty {
          Text("No Chrome, Brave or Edge window is open.")
            .font(.bodySm)
            .foregroundStyle(Color(.onSurfaceVariant))
        }
        ForEach(session.notes, id: \.self) { note in
          VStack(alignment: .leading, spacing: 8) {
            warning(note.message)
            if let permission = note.permission {
              Button("Open System Settings") { PermissionHelper.open(permission) }
                .buttonStyle(SecondaryButtonStyle())
            }
          }
        }
      }
    } else {
      ProgressView().controlSize(.small)
    }
  }

  private func warning(_ text: String) -> some View {
    Label(text, systemImage: "exclamationmark.triangle")
      .font(.bodySm)
      .foregroundStyle(Color(.warning))
  }

  private func tabRow(_ tab: CapturedTab, listing: TabListing, at index: Int) -> some View {
    HStack(spacing: 8) {
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: tab.displayTitle).font(.titleMd).lineLimit(1)
        Text(verbatim: tab.address)
          .font(.monoSm)
          .foregroundStyle(Color(.onSurfaceVariant))
          .lineLimit(1)
      }
      Spacer(minLength: 12)
      switch listing {
      case .notWebPage:
        Text("Not a web page").font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
      case .inWorkspace:
        Text("In workspace").font(.bodySm).foregroundStyle(Color(.primary))
      case .repeated, .new:
        EmptyView()
      }
      Toggle(
        tab.displayTitle,
        isOn: Binding(
          get: { capture.checkedTabs.contains(index) },
          set: { isChecked in
            if isChecked {
              capture.checkedTabs.insert(index)
            } else {
              capture.checkedTabs.remove(index)
            }
          })
      )
      .toggleStyle(.checkbox)
      .labelsHidden()
      .disabled(listing == .notWebPage)
    }
    .padding(12)
    .opacity(listing == .notWebPage ? 0.5 : 1)
  }

  private func save() {
    if let picked {
      hub.addCapture(
        capture.checkedApps, tabs: capture.pickedTabs, profile: capture.profile, to: picked.id,
        group: group ?? picked.groups[0].id, savesFrames: capture.savesFrames)
      return dismiss()
    }
    switch Workspace.validatedName(name, excluding: nil, among: hub.store.workspaces) {
    case .success(let name):
      hub.add(capture.workspace(named: name))
      dismiss()
    case .failure(let error):
      // The field shows only a name's first line, so the error would seem to refuse that line.
      name = name.oneLine
      refusal = (name, error)
    }
  }
}
