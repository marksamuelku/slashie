import SwiftUI

/// The Welcome to Slashie window: three steps, then the hub.
struct OnboardingView: View {
  let hub: Hub

  @Environment(\.openWindow) private var openWindow
  @Environment(\.dismissWindow) private var dismissWindow
  @State private var step = Onboarding.Step.overview
  @State private var isQuitting = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      header
      VStack(alignment: .leading, spacing: 16) {
        Text("Step \(step.rawValue) of \(Onboarding.Step.allCases.count)")
          .font(.labelSm)
          .foregroundStyle(Color(.onSurfaceVariant))
        switch step {
        case .overview: OverviewStep()
        case .permissions: PermissionsStep(isAccessibilityGranted: hub.isAccessibilityGranted)
        case .firstWorkspace:
          FirstWorkspaceStep(
            // The hub refuses a request while one of its sheets is up; the window stays then, so
            // the card isn't spent on nothing.
            newWorkspace: {
              openWindow(id: "hub")
              hub.requestNewWorkspace()
              if hub.isCreatingWorkspace { close() }
            },
            // Into a new workspace, whatever the hub has selected: the step creates one.
            capture: {
              openWindow(id: "hub")
              hub.requestCapture(saveTo: nil)
              // A refused request leaves an earlier capture sheet up, maybe on another workspace.
              if let capture = hub.capture, capture.saveTo == nil { close() }
            })
        }
      }
      .padding(24)
      .frame(maxHeight: .infinity, alignment: .top)
      footer
    }
    .frame(width: 720, height: 640)
    .background(Color(.neutralBg))
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
    ) { _ in
      isQuitting = true
    }
    // Every way out but quitting marks it done: Skip Setup, Finish Setup, a card, the close
    // button and ⌘W all close the window.
    // The window's state outlives a close: Help › Welcome to Slashie would reopen on the last step.
    .onAppear { step = .overview }
    .onDisappear {
      guard !isQuitting else { return }
      hub.settings.onboardingCompleted = true
      openWindow(id: "hub")
    }
  }

  private func close() {
    dismissWindow(id: "onboarding")
  }

  private var header: some View {
    HStack(spacing: 8) {
      ForEach(Onboarding.Step.allCases, id: \.self) { pill in
        if pill != .overview {
          Image(systemName: "chevron.right")
            .font(.labelSm)
            .foregroundStyle(Color(.onSurfaceVariant))
            .accessibilityHidden(true)
        }
        Button {
          step = pill
        } label: {
          Text("\(pill.rawValue) \(pill.title)")
            .font(.labelLg)
            .foregroundStyle(Color(pill == step ? .neutralText : .onSurfaceVariant))
            .padding(.vertical, 4)
            .padding(.horizontal, 12)
            .background(pill == step ? Color(.surfaceContainerLowest) : .clear, in: .capsule)
            .overlay(Capsule().strokeBorder(pill == step ? Color(.outlineVariant) : .clear))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(pill == step ? .isSelected : [])
      }
      Spacer()
      Button("Skip Setup", action: close)
        .buttonStyle(.plain)
        .font(.labelLg)
        .foregroundStyle(Color(.onSurfaceVariant))
    }
    .padding(.horizontal, 24)
    .padding(.vertical, 16)
    .overlay(alignment: .bottom) { Divider().overlay(Color(.outlineVariant)) }
  }

  private var footer: some View {
    HStack(spacing: 8) {
      Spacer()
      Button("Back") {
        if let previous = Onboarding.Step(rawValue: step.rawValue - 1) { step = previous }
      }
      .buttonStyle(SecondaryButtonStyle())
      .disabled(!step.canGoBack)
      Button(step.primaryTitle) {
        if let next = Onboarding.Step(rawValue: step.rawValue + 1) {
          step = next
        } else {
          close()
        }
      }
      .buttonStyle(PrimaryButtonStyle())
      .keyboardShortcut(.defaultAction)
    }
    .padding(.horizontal, 24)
    .padding(.vertical, 16)
    .overlay(alignment: .top) { Divider().overlay(Color(.outlineVariant)) }
  }
}

private struct StepTitle: View {
  let title: String
  let text: String

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(title).font(.headlineLg).foregroundStyle(Color(.neutralText))
      Text(text).font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}

private struct OverviewStep: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      StepTitle(
        title: "One click to switch between jobs without losing your flow.",
        text:
          "Save each job’s apps, browser profile and tabs as a workspace, and open all of it at once."
      )
      HStack(alignment: .top, spacing: 16) {
        tile(
          "square.grid.2x2", "Your Apps, Together",
          "Each job’s apps open in one click, with the documents they need.")
        tile(
          "globe", "The Right Browser Profile",
          "Tabs open in the job’s own Chrome, Brave or Edge profile.")
        tile("command", "From Anywhere", "Switch from the menu bar, with ⌃⌥⌘1…9, or with ⌃⌥Space.")
      }
      // The tiles share the tallest one's height, not the window's.
      .fixedSize(horizontal: false, vertical: true)
    }
  }

  private func tile(_ symbol: String, _ title: String, _ line: String) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      SymbolBox(symbol: symbol)
      Text(title).font(.titleMd).foregroundStyle(Color(.neutralText))
      Text(line).font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(16)
    .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(.outlineVariant)))
  }
}

private struct PermissionsStep: View {
  let isAccessibilityGranted: Bool

  @State private var browsers = ChromiumBrowser.detectInstalled()

  var body: some View {
    let rows = Onboarding.profileRows(browsers)
    VStack(alignment: .leading, spacing: 16) {
      StepTitle(
        title: "Let Slashie place windows and read browser profiles",
        text: "Both are optional: apps and tabs open without them.")
      VStack(spacing: 0) {
        PermissionRow(
          symbol: "accessibility", title: "Accessibility",
          line:
            "Puts windows back where you saved them, and hides other workspaces when you switch."
        ) {
          if isAccessibilityGranted { granted } else { grantButton(.accessibility) }
        }
        Divider().overlay(Color(.outlineVariant))
        PermissionRow(
          symbol: "lock.shield", title: "Full Disk Access",
          line: "Reads your Chrome, Brave and Edge profiles, so tabs open in the right one."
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
      Text("macOS asks before Slashie controls a browser, the first time it needs to.")
        .font(.bodySm)
        .foregroundStyle(Color(.onSurfaceVariant))
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          Text("Detected Browser Profiles").font(.titleMd).foregroundStyle(Color(.neutralText))
          Spacer()
          Text(Onboarding.profileCount(rows.count { $0.status == .ready }))
            .font(.monoSm)
            .foregroundStyle(Color(.onSurfaceVariant))
        }
        .padding(12)
        ScrollView {
          VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
              Divider().overlay(Color(.outlineVariant))
              ProfileStatusRow(row: row)
            }
          }
        }
        .scrollBounceBehavior(.basedOnSize)
      }
      .card()
    }
    // A profile added in a browser, or a grant made in System Settings, shows on return.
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
      SymbolBox(symbol: symbol)
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.titleMd).foregroundStyle(Color(.neutralText))
        Text(line).font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer()
      status.fixedSize()
    }
    .padding(12)
  }
}

private struct ProfileStatusRow: View {
  let row: Onboarding.ProfileRow

  var body: some View {
    HStack {
      Text(row.title).font(.bodySm).foregroundStyle(Color(.neutralText))
      Spacer()
      switch row.status {
      case .ready:
        Label("Ready", systemImage: "checkmark.circle.fill").foregroundStyle(Color(.success))
      case .needsFullDiskAccess:
        Label("Needs Full Disk Access", systemImage: "exclamationmark.triangle.fill")
          .foregroundStyle(Color(.warning))
      case .unreadable(let note):
        Text("Couldn’t read its profiles").foregroundStyle(Color(.onSurfaceVariant))
          .help(note)
      }
    }
    .font(.labelLg)
    .padding(.horizontal, 12)
    .padding(.vertical, 8)
  }
}

private struct FirstWorkspaceStep: View {
  let newWorkspace: () -> Void
  let capture: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      StepTitle(
        title: "Create your first workspace",
        text: "Name a job and pick its apps, or save what’s open right now.")
      HStack(alignment: .top, spacing: 16) {
        card("plus.rectangle", "New Workspace", "Name it and pick its apps.", newWorkspace)
        card(
          "camera.viewfinder", "Capture Current Session", "Save the apps and tabs open now.",
          capture)
      }
    }
  }

  private func card(
    _ symbol: String, _ title: String, _ line: String, _ action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 8) {
        SymbolBox(symbol: symbol)
        Text(title).font(.titleMd).foregroundStyle(Color(.neutralText))
        Text(line).font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(16)
    }
    .buttonStyle(CardButtonStyle())
  }
}

/// A card that is one button: its border turns `primary` on hover.
private struct CardButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    Card(configuration: configuration)
  }

  private struct Card: View {
    let configuration: Configuration
    @State private var isHovered = false

    var body: some View {
      configuration.label
        .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 8))
        .overlay(
          RoundedRectangle(cornerRadius: 8)
            .strokeBorder(isHovered ? Color(.primary) : Color(.outlineVariant))
        )
        .contentShape(.rect(cornerRadius: 8))
        .opacity(configuration.isPressed ? 0.7 : 1)
        .onHover { isHovered = $0 }
    }
  }
}

private struct SymbolBox: View {
  let symbol: String

  var body: some View {
    Image(systemName: symbol)
      .font(.system(size: 18))
      .foregroundStyle(Color(.onSecondaryContainer))
      .frame(width: 40, height: 40)
      .background(Color(.secondaryContainer), in: .rect(cornerRadius: 8))
      .accessibilityHidden(true)
  }
}

extension View {
  fileprivate func card() -> some View {
    background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 8))
      .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(.outlineVariant)))
  }
}
