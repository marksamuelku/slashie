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
    VStack(spacing: 0) {
      header
      Group {
        switch step {
        case .welcome:
          VStack(spacing: 18) {
            WelcomeAnimation()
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
      .padding(.horizontal, 48)
      .padding(.top, 25)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      footer
    }
    // Grows up under the hidden title bar, so the header shares its row with the window buttons.
    .frame(maxHeight: .infinity)
    .ignoresSafeArea(.container, edges: .top)
    // The window adds the title bar's 32 pt to this, for 540 pt in all.
    .frame(width: 720, height: 508)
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
    VStack(spacing: 10) {
      // Stands in for the hidden title bar's title; VoiceOver reads the window's own.
      Text("Welcome to Slashie").fontWeight(.semibold).accessibilityHidden(true)
      HStack(spacing: 7) {
        ForEach(1...6, id: \.self) { index in
          Circle()
            .fill(
              Color(nsColor: index == entries.step.rawValue ? .labelColor : .tertiaryLabelColor)
            )
            .frame(width: 7, height: 7)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Step \(entries.step.rawValue) of 6")
    }
    .frame(maxWidth: .infinity)
    .overlay(alignment: .topTrailing) {
      Button("Skip", action: close)
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
    }
    .padding(.horizontal, 18)
    .padding(.top, 8)
    .padding(.bottom, 4)
    .gesture(WindowDragGesture())
  }

  private var footer: some View {
    let step = entries.step
    return HStack(spacing: 8) {
      if step == .tryIt {
        Button("Make Another") { entries = Entries(step: .name) }
      }
      Spacer()
      if step.showsBack {
        Button("Back") {
          if let previous = Onboarding.Step(rawValue: step.rawValue - 1) { entries.step = previous }
        }
      }
      Button(step.primaryTitle) {
        switch step {
        case .tabs: create()
        case .tryIt: done()
        default: if let next = Onboarding.Step(rawValue: step.rawValue + 1) { entries.step = next }
        }
      }
      .buttonStyle(.borderedProminent)
      .keyboardShortcut(.defaultAction)
      .disabled(
        !Onboarding.isPrimaryEnabled(
          on: step, name: entries.name, among: hub.store.workspaces, capture: entries.capture))
    }
    .buttonStyle(.bordered)
    .controlSize(.large)
    .padding(.horizontal, 20)
    .frame(height: 64)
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
    VStack(spacing: 6) {
      // A long name in Apps' title would push the list out of the fixed-height window.
      Text(title).font(.title.bold()).lineLimit(2)
      if let text {
        Text(text).foregroundStyle(.secondary)
      }
    }
    .multilineTextAlignment(.center)
    .fixedSize(horizontal: false, vertical: true)
  }
}

private struct PermissionsStep: View {
  let isAccessibilityGranted: Bool

  @State private var browsers = ChromiumBrowser.detectInstalled()

  var body: some View {
    VStack(spacing: 18) {
      StepTitle(title: "Two permissions help", text: "Both are optional.")
      RowBox {
        PermissionRow(
          symbol: "accessibility", title: "Accessibility", line: "Saves where windows sit."
        ) {
          if isAccessibilityGranted { granted } else { grantButton(.accessibility) }
        }
        Divider()
        PermissionRow(
          symbol: "lock.shield", title: "Full Disk Access", line: "Finds your browser profiles."
        ) {
          switch Onboarding.FullDiskAccess(browsers) {
          case .granted: granted
          case .notGranted: grantButton(.fullDiskAccess)
          case .notNeededYet:
            Text("Not Needed Yet").foregroundStyle(.secondary)
          }
        }
      }
      .frame(width: 520)
      .padding(.top, 10)
    }
    // A grant made in System Settings shows on return.
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in
      browsers = ChromiumBrowser.detectInstalled()
    }
  }

  private var granted: some View {
    Label("Granted", systemImage: "checkmark")
      .foregroundStyle(.green)
  }

  private func grantButton(_ permission: Permission) -> some View {
    Button("Grant Access") { PermissionHelper.open(permission) }
  }
}

private struct PermissionRow<Status: View>: View {
  let symbol: String
  let title: String
  let line: String
  @ViewBuilder let status: Status

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: symbol)
        .font(.title3)
        .foregroundStyle(Color.accentColor)
        .frame(width: 28)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
        Text(line).font(.subheadline).foregroundStyle(.secondary)
      }
      Spacer()
      status.fixedSize()
    }
    .padding(.vertical, 8)
  }
}

private struct NameStep: View {
  @Binding var entries: Entries
  let refusal: Workspace.NameError?

  @FocusState private var isFocused: Bool
  @Environment(\.appearsActive) private var appearsActive

  var body: some View {
    VStack(spacing: 18) {
      StepTitle(
        title: "Name a job", text: "Open its apps and tabs first. Slashie saves what’s open.")
      VStack(alignment: .leading, spacing: 6) {
        // A rounded-border field ignores the large control size and stays 24 pt tall, so the
        // 36 pt field the mockup draws is a plain field in its own border and focus ring.
        TextField("Name", text: $entries.name, prompt: Text("Client A"))
          .textFieldStyle(.plain)
          .font(.title3.weight(.regular))
          .labelsHidden()
          .focused($isFocused)
          .padding(.horizontal, 10)
          .frame(width: 360, height: 36)
          // The padding around the text takes a click too, as a native field's bezel does.
          .contentShape(.rect(cornerRadius: 8))
          .onTapGesture { isFocused = true }
          .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 8))
          .overlay {
            // As a native ring, shown only while the window is key.
            let showsRing = isFocused && appearsActive
            RoundedRectangle(cornerRadius: 8)
              .strokeBorder(
                showsRing ? Color.accentColor.opacity(0.6) : Color(nsColor: .separatorColor),
                lineWidth: showsRing ? 3 : 1)
          }
        if let refusal {
          Label(refusal.message, systemImage: "exclamationmark.circle")
            .font(.callout)
            .foregroundStyle(.red)
        }
      }
      .padding(.top, 15)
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
    VStack(spacing: 18) {
      StepTitle(title: "Which apps are part of \(name)?")
      VStack(alignment: .leading, spacing: 10) {
        if let rows = capture.rows {
          RowBox {
            if rows.isEmpty {
              Text("No apps are open.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 38)
            } else {
              ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Divider() }
                self.row(row, at: index)
              }
            }
          }
        } else {
          ProgressView().controlSize(.small)
        }
        HStack(spacing: 8) {
          Button("Add App…", action: addApps)
          Button("Rescan", systemImage: "arrow.clockwise") { Task { await scan() } }
            .disabled(capture.rows == nil)
        }
      }
      .frame(width: 520, alignment: .leading)
      .padding(.top, 8)
    }
    // Only the first time: Back then Continue keeps the checks.
    .task {
      if capture.rows == nil { await scan() }
    }
  }

  private func row(_ row: SessionCapture.Row, at index: Int) -> some View {
    HStack(spacing: 10) {
      AppIcon(url: row.app.url, size: 28)
      Text(verbatim: row.app.name).lineLimit(1)
      Spacer(minLength: 12)
      Toggle(
        row.app.name,
        isOn: Binding(get: { row.isChecked }, set: { capture.rows?[index].isChecked = $0 })
      )
      .toggleStyle(.checkbox)
      .labelsHidden()
    }
    .frame(minHeight: 38)
  }

  /// The running apps at their default checks, then the added ones not running now, checked.
  private func scan() async {
    capture.rows = nil
    capture.list(await CapturedApp.readSession())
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
    VStack(spacing: 18) {
      StepTitle(title: "Which tabs are part of \(name)?")
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 8) {
          if capture.session?.profiles.isEmpty == false { profilePicker }
          Spacer()
          Button("Rescan", systemImage: "arrow.clockwise") { Task { await capture.scanTabs() } }
            .disabled(capture.session == nil)
        }
        content
      }
      .frame(width: 520, alignment: .leading)
      .padding(.top, 8)
    }
    // Only the first time: Back then Continue keeps the profile and checks.
    .task {
      if capture.session == nil { await capture.scanTabs() }
    }
  }

  @ViewBuilder private var content: some View {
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
        RowBox {
          Text("No Chrome, Brave or Edge window is open.")
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 38)
        }
      }
      ForEach(session.notes, id: \.self) { note in
        VStack(alignment: .leading, spacing: 8) {
          warning(note.message)
          if let permission = note.permission {
            Button("Open System Settings") { PermissionHelper.open(permission) }
          }
        }
      }
    } else {
      ProgressView().controlSize(.small)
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
    return RowBox {
      ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
        if index > 0 { Divider() }
        row(tab, isWebPage: listings[index] != .notWebPage, at: index)
      }
    }
  }

  private func row(_ tab: CapturedTab, isWebPage: Bool, at index: Int) -> some View {
    HStack(spacing: 10) {
      // Stands in for the favicon until the app can read one (#260).
      Image(systemName: "globe")
        .foregroundStyle(.secondary)
        .frame(width: 16)
        .accessibilityHidden(true)
      Text(verbatim: tab.displayTitle).lineLimit(1)
      Spacer(minLength: 12)
      if !isWebPage {
        Text("Not a web page").font(.subheadline).foregroundStyle(.secondary)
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
    .frame(minHeight: 38)
    .opacity(isWebPage ? 1 : 0.5)
    .help(tab.address)
  }

  private func warning(_ text: String) -> some View {
    Label(text, systemImage: "exclamationmark.triangle")
      .font(.callout)
      .foregroundStyle(.orange)
  }
}

private struct TryItStep: View {
  let hub: Hub
  let workspace: Workspace

  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    VStack(spacing: 18) {
      Image(systemName: workspace.icon)
        .font(.system(size: 30))
        .foregroundStyle(Color.accentColor)
        .frame(width: 64, height: 64)
        .background {
          RoundedRectangle(cornerRadius: 14)
            .fill(Color(.card))
            .shadow(color: .black.opacity(colorScheme == .light ? 0.08 : 0), radius: 0.5, y: 1)
        }
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color(.cardBorder)) }
        .padding(.top, 16)
        .accessibilityHidden(true)
      StepTitle(title: "\(workspace.name) is ready", text: "Open it from anywhere.")
      RowBox {
        let rows = Onboarding.tryItRows(
          for: workspace, quickSwitcher: hub.settings.quickSwitcherHotkey,
          taken: hub.hotkeys.taken)
        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
          if index > 0 { Divider() }
          self.row(row, isDone: hub.reached.contains(row.reached))
        }
      }
      .frame(width: 440)
    }
  }

  private func row(_ row: Onboarding.TryItRow, isDone: Bool) -> some View {
    HStack(spacing: 10) {
      Image(systemName: isDone ? "checkmark" : "circle")
        .font(.system(size: 16, weight: isDone ? .bold : .regular))
        .foregroundStyle(Color(nsColor: isDone ? .systemGreen : .tertiaryLabelColor))
        .frame(width: 18)
      Text(row.title)
      Spacer()
    }
    .frame(minHeight: 44)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(row.title)
    .accessibilityValue(isDone ? "Done" : "Not done")
  }
}

/// A grouped box of rows that hugs them, and scrolls once they outgrow the window.
private struct RowBox<Rows: View>: View {
  @ViewBuilder let rows: Rows

  var body: some View {
    GroupBox {
      ViewThatFits(in: .vertical) {
        column
        ScrollView { column }
          .scrollBounceBehavior(.basedOnSize)
      }
    }
  }

  /// The box's own inset is about 5 pt; the mockups draw rows and dividers 15 pt in.
  private var column: some View {
    VStack(spacing: 0) { rows }
      .padding(.horizontal, 10)
  }
}
