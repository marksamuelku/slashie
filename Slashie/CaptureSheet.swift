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
  /// The scroll view's width and its content's; they differ by the legacy scroll bar showing.
  @State private var scrollWidth: CGFloat = 0
  @State private var contentWidth: CGFloat = 0
  /// The picked profile's, keyed by the tab's address.
  @State private var favicons: [String: NSImage] = [:]
  @Environment(\.dismiss) private var dismiss

  init(hub: Hub, saveTo: Workspace.ID?) {
    self.hub = hub
    _saveTo = State(initialValue: saveTo)
    _capture = State(
      initialValue: SessionCapture(savingTo: hub.store.workspaces.first { $0.id == saveTo }))
  }

  private var picked: Workspace? { hub.store.workspaces.first { $0.id == saveTo } }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Label {
          Text("Capture Current Session").font(.title2).bold()
        } icon: {
          Image(systemName: "camera.viewfinder").font(.title2).foregroundStyle(.tint)
        }
        Spacer()
        Button("Rescan Windows", systemImage: "arrow.clockwise") { Task { await capture.scan() } }
          .buttonStyle(.bordered)
          .disabled(capture.apps == nil || capture.session == nil)
      }

      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          destination

          VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
              Text("Apps").font(.headline)
              Spacer()
              if let apps = capture.apps {
                count(capture.checkedApps.count, of: apps.count)
              }
            }
            apps
          }

          VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
              Text("Tabs").font(.headline)
              Spacer()
              if !capture.tabs.isEmpty {
                count(capture.checkedTabs.count, of: capture.tabs.count)
              }
              if capture.session != nil { profilePicker }
            }
            tabsList
          }

          Toggle("Save window positions", isOn: $capture.savesFrames)
            .toggleStyle(.checkbox)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) {
          $0.size.width
        } action: {
          contentWidth = $0
        }
      }
      .onGeometryChange(for: CGFloat.self) {
        $0.size.width
      } action: {
        scrollWidth = $0
      }
      // A legacy scroll bar, while one shows, takes its width from the lists. Moved into the
      // sheet's margin, it leaves them ending where the title row does. Measured rather than read
      // from the scroll bar setting: with the lists fitting, no scroll bar shows.
      .padding(.trailing, contentWidth - scrollWidth)

      footer
    }
    .padding(20)
    // A fixed height, the hub's smallest: a sheet that grew after the scan stayed where it was
    // presented and ran off the bottom of a 13-inch screen, buttons and all.
    .frame(width: 640, height: 520)
    .task { await capture.scan() }
    .onActivation {
      Task {
        await capture.rescanOnGrant(isGranted: Permission.accessibility.isGranted) {
          await capture.scan()
        }
      }
    }
  }

  private var footer: some View {
    // Nil while the session is being read: what would be saved isn't known yet.
    let changes =
      capture.apps == nil || capture.session == nil
      ? nil : capture.changes(to: picked, group: group)
    return HStack {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 0) {
          Text(verbatim: destinationName)
          if let changes { Text(" · ") + Text(changes.summary) }
        }
        VStack(alignment: .leading) {
          Text(verbatim: destinationName).truncationMode(.middle)
          if let changes { Text(changes.summary) }
        }
      }
      .font(.callout)
      .foregroundStyle(.secondaryText)
      .monospacedDigit()
      .lineLimit(1)
      .accessibilityElement(children: .combine)
      Spacer(minLength: 12)
      Button("Cancel", role: .cancel) { dismiss() }
        .keyboardShortcut(.cancelAction)
      Button(saveTo == nil ? "Create Workspace" : "Update Workspace", action: save)
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
        .disabled(
          !capture.canSave || (saveTo == nil ? refusal?.name == name : changes?.isEmpty != false))
    }
  }

  /// "Studio › Morning Ops": the group only when there are several to pick from.
  private var destinationName: String {
    guard let picked else { return "New Workspace" }
    guard picked.groups.count > 1 else { return picked.name }
    let group = picked.groups.first { $0.id == group } ?? picked.groups[0]
    return "\(picked.name) › \(group.name)"
  }

  private func count(_ checked: Int, of all: Int) -> some View {
    Text("\(checked) of \(all) selected")
      .font(.callout)
      .foregroundStyle(.secondaryText)
      .monospacedDigit()
  }

  @ViewBuilder private var destination: some View {
    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
      GridRow {
        Text("Save To").gridColumnAlignment(.trailing)
        Picker("Save To", selection: $saveTo) {
          Text("New Workspace").tag(Workspace.ID?.none)
          Divider()
          ForEach(hub.store.workspaces) { Text(verbatim: $0.name).tag(Optional($0.id)) }
        }
        .labelsHidden()
        // As wide as the Name field at most: a pop-up is as wide as its longest name.
        .frame(maxWidth: 264, alignment: .leading)
        .onChange(of: saveTo) {
          group = nil
          hub.capture?.saveTo = saveTo
          capture.savingTo = picked
        }
      }
      if let picked {
        if picked.groups.count > 1 {
          GridRow {
            Text("Group")
            Picker("Group", selection: $group) {
              ForEach(picked.groups) { group in
                Text(verbatim: group.name)
                  .tag(group.id == picked.groups[0].id ? nil : Optional(group.id))
              }
            }
            .labelsHidden()
            .frame(maxWidth: 264, alignment: .leading)
          }
        }
      } else {
        GridRow(alignment: .firstTextBaseline) {
          Text("Name")
          VStack(alignment: .leading, spacing: 4) {
            TextField("Name", text: $name, prompt: Text("Workspace Name"))
              .textFieldStyle(.roundedBorder)
              .labelsHidden()
              .frame(width: 264)
            if let refusal, refusal.name == name {
              Label(refusal.error.message, systemImage: "exclamationmark.circle")
                .font(.callout)
                .labelStyle(.error)
            }
          }
        }
      }
    }
  }

  @ViewBuilder private var apps: some View {
    if let apps = capture.apps {
      if apps.isEmpty {
        Text("No other apps are open.").foregroundStyle(.secondaryText)
      } else {
        list {
          ForEach(Array(apps.enumerated()), id: \.offset) { index, app in
            if index > 0 { Divider() }
            row(app)
          }
        }
      }
    } else {
      ProgressView().controlSize(.small)
    }
  }

  private func row(_ app: CapturedApp) -> some View {
    let isListed = picked?.lists(app.url) == true
    let detail = [app.window.title ?? "", isListed ? "In workspace" : "", app.window.position]
    return CheckboxRow(
      name: app.name, detail: detail.filter { !$0.isEmpty }.joined(separator: ", "),
      isOn: $capture[isAppChecked: app], minHeight: 44
    ) {
      AppIcon(url: app.url, size: 28)
      VStack(alignment: .leading, spacing: 1) {
        Text(verbatim: app.name).lineLimit(1)
        if let title = app.window.title, !title.isEmpty {
          Text(verbatim: title)
            .font(.subheadline)
            .foregroundStyle(.secondaryText)
            .lineLimit(1)
        }
      }
      Spacer(minLength: 12)
      if isListed {
        Text("In workspace").font(.callout).foregroundStyle(.tint)
      }
      Text(verbatim: app.window.position)
        .font(.callout)
        .foregroundStyle(.secondaryText)
        .monospacedDigit()
        .lineLimit(1)
    }
  }

  private func list(@ViewBuilder rows: () -> some View) -> some View {
    GroupBox {
      VStack(spacing: 0) { rows() }
        // The box's own inset is about 5 pt; the mockup draws rows and dividers 15 pt in.
        .padding(.horizontal, 10)
    }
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
          .foregroundStyle(.secondaryText)
      } else {
        if let open = session.profiles.first(where: { $0.target == profile }) {
          if open.tabs != nil {
            let request = FaviconRequest(profile: profile, pages: capture.tabs.map(\.tab.address))
            list {
              ForEach(Array(capture.tabs.enumerated()), id: \.offset) { index, listed in
                if index > 0 { Divider() }
                tabRow(listed.tab, listing: listed.listing, at: index)
              }
            }
            .loadingFavicons(request, into: $favicons)
          } else {
            warning(
              "Slashie isn’t allowed to read \(open.browser.rawValue)’s tabs. Turn it on in System Settings › Privacy & Security › Automation."
            )
          }
        } else if let profile, case .chromium(let browser, _) = profile,
          !session.notes.contains(where: { $0.browser == browser })
        {
          Text(verbatim: "No window of \(profile.label(among: capture.browsers)) is open.")
            .foregroundStyle(.secondaryText)
        } else if profile == nil, session.profiles.isEmpty, session.notes.isEmpty {
          Text("No Chrome, Brave or Edge window is open.")
            .foregroundStyle(.secondaryText)
        }
        ForEach(session.notes, id: \.self) { note in
          VStack(alignment: .leading, spacing: 8) {
            warning(note.message)
            if let permission = note.permission {
              Button("Open System Settings") { PermissionHelper.open(permission) }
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
      .font(.callout)
      .labelStyle(.warning)
  }

  private func tabRow(_ tab: CapturedTab, listing: TabListing, at index: Int) -> some View {
    let status: String? =
      switch listing {
      case .notWebPage: "Not a web page"
      case .inWorkspace: "In workspace"
      case .repeated, .new: nil
      }
    return CheckboxRow(
      name: tab.displayTitle, detail: status.map { "\($0), \(tab.address)" } ?? tab.address,
      isOn: $capture[isTabChecked: index], minHeight: 34
    ) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        // Centred in the apps' icon column.
        FaviconImage(image: favicons[tab.address])
          .frame(width: 28)
          .accessibilityHidden(true)
        Text(verbatim: tab.displayTitle)
        Text(verbatim: tab.address)
          .font(.subheadline)
          .foregroundStyle(.secondaryText)
          .truncationMode(.middle)
      }
      .lineLimit(1)
      Spacer(minLength: 12)
      if let status {
        Text(status)
          .font(.callout)
          .foregroundStyle(
            listing == .inWorkspace ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondaryText))
      }
    }
    .disabled(listing == .notWebPage)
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
