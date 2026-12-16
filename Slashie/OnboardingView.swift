import SwiftUI

/// The Welcome to Slashie window: Welcome, Permissions, Name, Apps, Tabs, which saves the first
/// workspace, and Try It, which has the person open it.
struct OnboardingView: View {
  let hub: Hub
  /// Counts Help › Welcome to Slashie, which starts the window over even while it is open.
  let starts: Int

  @Environment(\.openWindow) private var openWindow
  @Environment(\.dismissWindow) private var dismissWindow
  @State private var entries = Entries()
  @State private var isQuitting = false

  var body: some View {
    let step = entries.step
    VStack(alignment: .leading, spacing: 0) {
      header
      Group {
        switch step {
        case .welcome:
          VStack(alignment: .leading, spacing: 24) {
            WelcomeAnimation().frame(maxWidth: .infinity)
            StepTitle(
              title: "One click opens a whole job.",
              text: "Its apps, browser profile and tabs, together.")
          }
        case .permissions: PermissionsStep(isAccessibilityGranted: hub.isAccessibilityGranted)
        case .name: NameStep(entries: $entries, refusal: nameRefusal)
        case .apps: AppsStep(entries: $entries, name: validName ?? "")
        case .tabs: TabsStep(capture: entries.capture, name: validName ?? "")
        case .tryIt:
          // Read from the store: the hub can rename it or change its hotkey meanwhile, and only
          // the stored copy has the hotkey `add` gave it.
          if let workspace = hub.store.workspaces.first(where: { $0.id == entries.created }) {
            TryItStep(hub: hub, workspace: workspace)
          }
        }
      }
      .padding(24)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      footer
    }
    .frame(width: 720, height: 640)
    .background(Color(.neutralBg))
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
    ) { _ in
      isQuitting = true
    }
    // Every way out but quitting marks it done: Skip, Create Workspace, the close button and ⌘W
    // all close the window.
    // The window's state outlives a close: Help › Welcome to Slashie would reopen on the last
    // screen, with its name and apps.
    .onAppear { entries = Entries() }
    // Opening a window that is already open doesn't run onAppear.
    .onChange(of: starts) { entries = Entries() }
    // Deleted in the hub, the workspace can't be tried: start the next one, as Make Another does.
    .onChange(of: hub.store.workspaces.map(\.id)) { _, ids in
      if entries.step == .tryIt, let created = entries.created, !ids.contains(created) {
        entries = Entries(step: .name)
      }
    }
    .onDisappear {
      guard !isQuitting else { return }
      hub.settings.onboardingCompleted = true
      openWindow(id: "hub")
    }
  }

  private var validName: String? {
    try? Workspace.validatedName(entries.name, excluding: nil, among: hub.store.workspaces).get()
  }

  /// Shown only once the person has typed: an empty field isn't a mistake yet.
  private var nameRefusal: Workspace.NameError? {
    guard entries.isNameEdited,
      case .failure(let error) = Workspace.validatedName(
        entries.name, excluding: nil, among: hub.store.workspaces)
    else { return nil }
    return error
  }

  private func close() {
    dismissWindow(id: "onboarding")
  }

  /// Opened from Help, the hub can hold a sheet or a refused name that selecting another
  /// workspace would lose: this brings the hub forward to settle that, and keeps this window.
  private func canSelectInHub() -> Bool {
    guard !hub.isPresenting, hub.commitName() else {
      openWindow(id: "hub")
      return false
    }
    return true
  }

  private func create() {
    // First, since it can save the hub's typed name, which the name below must not repeat.
    guard canSelectInHub() else { return }
    // A workspace of the same name can be made in the hub while this window is open.
    guard let validName else {
      entries.isNameEdited = true
      entries.step = .name
      return
    }
    let workspace = entries.capture.workspace(named: validName)
    hub.add(workspace)
    // A popover or switcher shown before now doesn't count.
    hub.reached = []
    entries.created = workspace.id
    entries.step = .tryIt
  }

  private func done() {
    guard canSelectInHub() else { return }
    // The hub's selection can have moved while Try It was up.
    hub.selection = entries.created
    close()
  }

  private var header: some View {
    HStack(spacing: 8) {
      HStack(spacing: 8) {
        ForEach(1...6, id: \.self) { index in
          Circle()
            .fill(Color(index == entries.step.rawValue ? .neutralText : .outlineVariant))
            .frame(width: 8, height: 8)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Step \(entries.step.rawValue) of 6")
      Spacer()
      Button("Skip", action: close)
        .buttonStyle(.plain)
        .font(.labelLg)
        .foregroundStyle(Color(.onSurfaceVariant))
    }
    .padding(.horizontal, 24)
    .padding(.vertical, 16)
    .overlay(alignment: .bottom) { Divider().overlay(Color(.outlineVariant)) }
  }

  private var footer: some View {
    let step = entries.step
    return HStack(spacing: 8) {
      if step == .tryIt {
        Button("Make Another") { entries = Entries(step: .name) }
          .buttonStyle(SecondaryButtonStyle())
      }
      Spacer()
      if step.showsBack {
        Button("Back") {
          if let previous = Onboarding.Step(rawValue: step.rawValue - 1) { entries.step = previous }
        }
        .buttonStyle(SecondaryButtonStyle())
      }
      Button(step.primaryTitle) {
        switch step {
        case .tabs: create()
        case .tryIt: done()
        default: if let next = Onboarding.Step(rawValue: step.rawValue + 1) { entries.step = next }
        }
      }
      .buttonStyle(PrimaryButtonStyle())
      .keyboardShortcut(.defaultAction)
      .disabled(
        !Onboarding.isPrimaryEnabled(
          on: step, name: entries.name, among: hub.store.workspaces, capture: entries.capture))
    }
    .padding(.horizontal, 24)
    .padding(.vertical, 16)
    .overlay(alignment: .top) { Divider().overlay(Color(.outlineVariant)) }
  }
}

/// What the person has entered, kept across Back.
@MainActor private struct Entries {
  var step = Onboarding.Step.welcome
  var name = ""
  var isNameEdited = false
  /// Its rows are nil until Apps first shows, its tabs until Tabs does.
  let capture = SessionCapture(savingTo: nil)
  /// Added with Add App…; a rescan keeps them.
  var addedApps: [AppItem] = []
  /// Saved by Create Workspace.
  var created: Workspace.ID?
}

private struct StepTitle: View {
  let title: String
  var text: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      // A long name in Apps' title would push the list out of the fixed-height window.
      Text(title).font(.headlineLg).foregroundStyle(Color(.neutralText)).lineLimit(2)
      if let text {
        Text(text).font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
      }
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}

private struct PermissionsStep: View {
  let isAccessibilityGranted: Bool

  @State private var browsers = ChromiumBrowser.detectInstalled()

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      StepTitle(title: "Two permissions help", text: "Both are optional.")
      VStack(spacing: 0) {
        PermissionRow(
          symbol: "accessibility", title: "Accessibility", line: "Saves where windows sit."
        ) {
          if isAccessibilityGranted { granted } else { grantButton(.accessibility) }
        }
        Divider().overlay(Color(.outlineVariant))
        PermissionRow(
          symbol: "lock.shield", title: "Full Disk Access", line: "Finds your browser profiles."
        ) {
          switch Onboarding.FullDiskAccess(browsers) {
          case .granted: granted
          case .notGranted: grantButton(.fullDiskAccess)
          case .notNeededYet:
            Text("Not Needed Yet").font(.labelLg).foregroundStyle(Color(.onSurfaceVariant))
          }
        }
      }
      .card()
    }
    // A grant made in System Settings shows on return.
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in
      browsers = ChromiumBrowser.detectInstalled()
    }
  }

  private var granted: some View {
    Label("Granted", systemImage: "checkmark.circle.fill")
      .font(.labelLg)
      .foregroundStyle(Color(.success))
  }

  private func grantButton(_ permission: Permission) -> some View {
    Button("Grant Access") { PermissionHelper.open(permission) }
      .buttonStyle(SecondaryButtonStyle())
  }
}

private struct PermissionRow<Status: View>: View {
  let symbol: String
  let title: String
  let line: String
  @ViewBuilder let status: Status

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: symbol)
        .font(.system(size: 18))
        .foregroundStyle(Color(.onSecondaryContainer))
        .frame(width: 40, height: 40)
        .background(Color(.secondaryContainer), in: .rect(cornerRadius: 8))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.titleMd).foregroundStyle(Color(.neutralText))
        Text(line).font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
      }
      Spacer()
      status.fixedSize()
    }
    .padding(12)
  }
}

private struct NameStep: View {
  @Binding var entries: Entries
  let refusal: Workspace.NameError?

  @FocusState private var isFocused: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      StepTitle(
        title: "Name a job", text: "Open its apps and tabs first. Slashie saves what’s open.")
      VStack(alignment: .leading, spacing: 4) {
        TextField("Name", text: $entries.name, prompt: Text("Client A"))
          .textFieldStyle(.roundedBorder)
          .labelsHidden()
          .frame(width: 320)
          .focused($isFocused)
        if let refusal {
          Label(refusal.message, systemImage: "exclamationmark.circle")
            .font(.bodySm)
            .foregroundStyle(Color(.error))
        }
      }
    }
    .onAppear { isFocused = true }
    .onChange(of: entries.name) { entries.isNameEdited = true }
  }
}

private struct AppsStep: View {
  @Binding var entries: Entries
  let name: String

  private var capture: SessionCapture { entries.capture }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        StepTitle(title: "Which apps are part of \(name)?")
        Spacer(minLength: 16)
        Button("Add App…", action: addApps)
          .buttonStyle(SecondaryButtonStyle())
        Button("Rescan", systemImage: "arrow.clockwise") { Task { await scan() } }
          .buttonStyle(SecondaryButtonStyle())
          .disabled(capture.rows == nil)
      }
      if let rows = capture.rows {
        if rows.isEmpty {
          Text("No apps are open.").font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
        } else {
          ScrollView {
            VStack(spacing: 0) {
              ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Divider().overlay(Color(.outlineVariant)) }
                self.row(row, at: index)
              }
            }
          }
          .scrollBounceBehavior(.basedOnSize)
          .card()
        }
      } else {
        ProgressView().controlSize(.small)
      }
    }
    // Only the first time: Back then Continue keeps the checks.
    .task {
      if capture.rows == nil { await scan() }
    }
  }

  private func row(_ row: SessionCapture.Row, at index: Int) -> some View {
    HStack(spacing: 8) {
      AppIcon(url: row.app.url, size: 24)
      Text(verbatim: row.app.name).font(.titleMd).lineLimit(1)
      Spacer(minLength: 12)
      Toggle(
        row.app.name,
        isOn: Binding(get: { row.isChecked }, set: { capture.rows?[index].isChecked = $0 })
      )
      .toggleStyle(.checkbox)
      .labelsHidden()
    }
    .padding(12)
  }

  /// The running apps at their default checks, then the added ones not running now, checked.
  private func scan() async {
    let capture = capture
    guard await capture.scanApps(reading: CapturedApp.readSession),
      // Help › Welcome to Slashie can start the window over meanwhile, with a list of its own.
      capture === entries.capture
    else { return }
    list(entries.addedApps)
  }

  /// A picked app that is already listed is checked instead of listed again.
  private func addApps() {
    let picked = AppItem.chooseFromApplications(excluding: [])
    entries.addedApps += picked.filter { item in
      !entries.addedApps.contains { item.isApp(at: $0.url) }
    }
    list(picked)
    capture.rows = capture.rows?.map { row in
      var row = row
      if picked.contains(where: { $0.isApp(at: row.app.url) }) { row.isChecked = true }
      return row
    }
  }

  private func list(_ added: [AppItem]) {
    let listed = (capture.rows ?? []).map(\.app.url)
    capture.rows? += added.filter { item in !listed.contains { item.isApp(at: $0) } }.map {
      .init(
        app: CapturedApp(url: $0.url, name: $0.name, bundleIdentifier: nil, window: .none),
        isChecked: true)
    }
  }
}

private struct TabsStep: View {
  let capture: SessionCapture
  let name: String

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        StepTitle(title: "Which tabs are part of \(name)?")
        Spacer(minLength: 16)
        if capture.session?.profiles.isEmpty == false { profilePicker }
        Button("Rescan", systemImage: "arrow.clockwise") { Task { await capture.scanTabs() } }
          .buttonStyle(SecondaryButtonStyle())
          .disabled(capture.session == nil)
      }
      if let session = capture.session {
        if let open = session.profiles.first(where: { $0.target == capture.profile }) {
          if let tabs = open.tabs {
            list(tabs)
          } else {
            warning(
              "Slashie isn’t allowed to read \(open.browser.rawValue)’s tabs. Turn it on in System Settings › Privacy & Security › Automation."
            )
          }
        } else if session.profiles.isEmpty, session.notes.isEmpty {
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
      } else {
        ProgressView().controlSize(.small)
      }
    }
    // Only the first time: Back then Continue keeps the profile and checks.
    .task {
      if capture.session == nil { await capture.scanTabs() }
    }
  }

  private var profilePicker: some View {
    Picker("Profile", selection: Bindable(capture).profile) {
      Text("None").tag(BrowserTarget?.none)
      ForEach(capture.session?.profiles ?? [], id: \.target) { open in
        Text(verbatim: open.target.label(among: capture.browsers)).tag(Optional(open.target))
      }
    }
    .labelsHidden()
    .fixedSize()
  }

  private func list(_ tabs: [CapturedTab]) -> some View {
    let listings = TabListing.listings(tabs, savingTo: nil)
    return ScrollView {
      VStack(spacing: 0) {
        ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
          if index > 0 { Divider().overlay(Color(.outlineVariant)) }
          row(tab, isWebPage: listings[index] != .notWebPage, at: index)
        }
      }
    }
    .scrollBounceBehavior(.basedOnSize)
    .card()
  }

  private func row(_ tab: CapturedTab, isWebPage: Bool, at index: Int) -> some View {
    HStack(spacing: 8) {
      Text(verbatim: tab.displayTitle).font(.titleMd).lineLimit(1)
      Spacer(minLength: 12)
      if !isWebPage {
        Text("Not a web page").font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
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
      .disabled(!isWebPage)
    }
    .padding(12)
    .opacity(isWebPage ? 1 : 0.5)
    .help(tab.address)
  }

  private func warning(_ text: String) -> some View {
    Label(text, systemImage: "exclamationmark.triangle")
      .font(.bodySm)
      .foregroundStyle(Color(.warning))
  }
}

private struct TryItStep: View {
  let hub: Hub
  let workspace: Workspace

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      StepTitle(title: "\(workspace.name) is ready", text: "Open it from anywhere.")
      VStack(spacing: 0) {
        let rows = Onboarding.tryItRows(
          for: workspace, quickSwitcher: hub.settings.quickSwitcherHotkey,
          taken: hub.hotkeys.taken)
        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
          if index > 0 { Divider().overlay(Color(.outlineVariant)) }
          self.row(row, isDone: hub.reached.contains(row.reached))
        }
      }
      .card()
    }
  }

  private func row(_ row: Onboarding.TryItRow, isDone: Bool) -> some View {
    HStack(spacing: 12) {
      Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
        .font(.system(size: 18))
        .foregroundStyle(Color(isDone ? .success : .outlineVariant))
      Text(row.title).font(.titleMd).foregroundStyle(Color(.neutralText))
      Spacer()
    }
    .padding(12)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(row.title)
    .accessibilityValue(isDone ? "Done" : "Not done")
  }
}

extension View {
  fileprivate func card() -> some View {
    background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 8))
      .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(.outlineVariant)))
  }
}
