import SwiftUI

/// The quick switcher's floating panel. Non-activating: it takes the keys without bringing Slashie
/// or its windows forward, so the app the person was in stays frontmost.
@MainActor final class QuickSwitcherPanel {
  private static let width: CGFloat = 672

  private let panel = KeyPanel(
    contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: true)
  private let hub: Hub
  /// Where the panel's top-left corner stays while the results change its height.
  private var topLeft = CGPoint.zero

  init(hub: Hub) {
    self.hub = hub
    panel.level = .floating
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.hidesOnDeactivate = false
    // On the Space the person is on, over a full-screen app too.
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    // A click in another app or another Slashie window closes it, running nothing.
    NotificationCenter.default.addObserver(
      forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.close() }
    }
  }

  var isVisible: Bool { panel.isVisible }

  func show() {
    let mouse = NSEvent.mouseLocation
    guard
      let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
        ?? NSScreen.main
    else { return }
    let visible = screen.visibleFrame
    topLeft = CGPoint(
      x: visible.midX - Self.width / 2, y: visible.maxY - visible.height / 5)
    // New each time, so the field opens empty with the first result selected.
    let content = NSHostingView(
      rootView: QuickSwitcherView(
        hub: hub, close: { [weak self] in self?.close() },
        // On the next turn: the height arrives during the panel's layout, and resizing the
        // window inside that pass makes AppKit lay it out again, recursively.
        fit: { height in DispatchQueue.main.async { [weak self] in self?.fit(height: height) } }))
    panel.contentView = content
    content.layoutSubtreeIfNeeded()
    fit(height: content.fittingSize.height)
    panel.makeKeyAndOrderFront(nil)
  }

  func close() {
    panel.orderOut(nil)
  }

  private func fit(height: CGFloat) {
    panel.setFrame(
      CGRect(x: topLeft.x, y: topLeft.y - height, width: Self.width, height: height),
      display: true)
    // The shadow follows the content's rounded corners, drawn at the last size.
    panel.invalidateShadow()
  }

  private final class KeyPanel: NSPanel {
    // A borderless panel refuses key status by default, and with it the search field's keys.
    override var canBecomeKey: Bool { true }
  }
}

private struct QuickSwitcherView: View {
  let hub: Hub
  let close: () -> Void
  let fit: (CGFloat) -> Void

  @State private var query = ""
  @State private var selection: QuickSwitcher.Row.ID?
  /// The pointer when the panel opened or an arrow key last moved the selection. A row that
  /// shows or scrolls under a still pointer reports a hover, which mustn't take the selection.
  @State private var keyedPointer = NSEvent.mouseLocation
  /// Read when the panel shows, not the hub's copy: the panel doesn't make Slashie active, which is
  /// when the hub reads it again.
  @State private var isAccessibilityGranted = Permission.accessibility.isGranted
  @FocusState private var isSearchFocused: Bool
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings

  private static let resultsTop = "resultsTop"

  private var results: QuickSwitcher.Results {
    QuickSwitcher.results(
      for: query, workspaces: hub.store.workspaces, active: hub.activeWorkspace,
      isAccessibilityGranted: isAccessibilityGranted)
  }

  var body: some View {
    let results = results
    VStack(spacing: 0) {
      searchField
      divider
      if results.rows.isEmpty {
        Text(verbatim: "No results for “\(query)”")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(16)
      } else {
        ScrollViewReader { proxy in
          ScrollView {
            VStack(spacing: 0) {
              let sections = [
                ("WORKSPACES", results.workspaces), ("LAUNCH GROUPS", results.groups),
                ("COMMANDS", results.commands),
              ].filter { !$0.1.isEmpty }
              ForEach(sections, id: \.0) { title, rows in
                if title != sections[0].0 { divider }
                section(title, rows: rows)
              }
            }
            .id(Self.resultsTop)
          }
          .frame(maxHeight: 400)
          .fixedSize(horizontal: false, vertical: true)
          // Scrolling to a row only brings the row into view: the first enabled row, and a new
          // query, scroll to the top so the section header above shows too.
          .onChange(of: selection) {
            if selection == QuickSwitcher.firstSelection(in: results.rows) {
              proxy.scrollTo(Self.resultsTop, anchor: .top)
            } else {
              proxy.scrollTo(selection)
            }
          }
          .onChange(of: query) { proxy.scrollTo(Self.resultsTop, anchor: .top) }
        }
      }
      divider
      footer
    }
    .frame(width: 672)
    .background(Color(.neutralBg))
    .clipShape(.rect(cornerRadius: 12))
    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(.outlineVariant)))
    .fixedSize(horizontal: false, vertical: true)
    .onGeometryChange(for: CGFloat.self, of: \.size.height, action: fit)
    .onAppear {
      selection = QuickSwitcher.firstSelection(in: results.rows)
      isSearchFocused = true
    }
    .onChange(of: query) { selection = QuickSwitcher.firstSelection(in: self.results.rows) }
  }

  private var searchField: some View {
    HStack(spacing: 12) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: 18))
        .foregroundStyle(Color(.primary))
      TextField("Search workspaces, groups and commands", text: $query)
        .textFieldStyle(.plain)
        .font(.titleLg)
        .foregroundStyle(Color(.neutralText))
        .focused($isSearchFocused)
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
          selection = QuickSwitcher.move(
            selection, by: press.key == .upArrow ? -1 : 1, in: results.rows)
          keyedPointer = NSEvent.mouseLocation
          return .handled
        }
        .onKeyPress(.escape) {
          close()
          return .handled
        }
        .onSubmit { run(results.rows.first { $0.id == selection }) }
      keyCap("esc")
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .background(Color(.surfaceContainerLowest))
  }

  private func section(_ title: String, rows: [QuickSwitcher.Row]) -> some View {
    VStack(spacing: 4) {
      HStack {
        Text(verbatim: title).font(.labelSm)
        Spacer()
        Text(verbatim: "\(rows.count)").font(.monoSm)
      }
      .foregroundStyle(Color(.onSurfaceVariant))
      .padding(.horizontal, 12)
      .padding(.vertical, 4)
      ForEach(rows) { row($0) }
    }
    .padding(8)
  }

  private func row(_ row: QuickSwitcher.Row) -> some View {
    let isSelected = row.id == selection
    let (name, symbol, summary, shortcut, action): (String, String, Text?, String?, String) =
      switch row {
      case .workspace(let workspace):
        (
          workspace.name, workspace.icon, MenuBarPopover.summary(workspace),
          workspace.hotkey?.description, "Open"
        )
      case .group(let group, let workspace):
        (
          group.name, "display",
          // The name as plain text: interpolated into a localized string, it is read as Markdown.
          Text(
            AttributedString("\(workspace.name) · ")
              + AttributedString(localized: "^[\(group.items.count) item](inflect: true)")),
          nil, "Open"
        )
      case .command(let command, _):
        (command.name, command.symbol, nil, command.shortcut, "Run")
      }
    let detail = row.disabledReason.map { Text($0) } ?? summary
    return Button {
      run(row)
    } label: {
      HStack(spacing: 12) {
        Image(systemName: symbol)
          .font(.system(size: 16))
          .foregroundStyle(Color(.primary))
          .frame(width: 32, height: 32)
          .background(Color(.surfaceContainer), in: .rect(cornerRadius: 4))
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: name)
            .font(.titleMd)
            .foregroundStyle(Color(.neutralText))
            .lineLimit(1)
          if let detail {
            detail
              .font(.bodySm)
              .foregroundStyle(Color(.onSurfaceVariant))
              .lineLimit(1)
          }
        }
        Spacer(minLength: 0)
        if let shortcut { keyCap(shortcut) }
        if isSelected {
          Text(verbatim: action).font(.labelLg).foregroundStyle(Color(.primary))
        }
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .background(
        isSelected ? Color(.surfaceContainerLowest) : .clear, in: .rect(cornerRadius: 6)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 6)
          .strokeBorder(isSelected ? Color(.outlineVariant) : .clear)
      )
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .disabled(!row.isEnabled)
    .opacity(row.isEnabled ? 1 : 0.5)
    // Continuous, so a pointer resting on a row when the panel opens selects it once it moves.
    .onContinuousHover { phase in
      if case .active = phase, row.isEnabled, NSEvent.mouseLocation != keyedPointer {
        selection = row.id
      }
    }
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .id(row.id)
  }

  private var footer: some View {
    HStack(spacing: 16) {
      ForEach([("↑↓", "Navigate"), ("↵", "Open"), ("esc", "Close")], id: \.0) { key, label in
        HStack(spacing: 4) {
          keyCap(key)
          Text(verbatim: label).font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
        }
      }
      Spacer()
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
    .background(Color(.surfaceContainerLow))
  }

  private var divider: some View {
    Color(.outlineVariant).frame(height: 1)
  }

  private func keyCap(_ key: String) -> some View {
    Text(verbatim: key)
      .font(.monoSm)
      .foregroundStyle(Color(.onSurfaceVariant))
      .padding(.horizontal, 6)
      .padding(.vertical, 2)
      .background(Color(.surfaceContainer), in: .rect(cornerRadius: 4))
      .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color(.outlineVariant)))
  }

  /// Beeps for a disabled row, or with nothing selected.
  private func run(_ row: QuickSwitcher.Row?) {
    guard let row, row.isEnabled else { return NSSound.beep() }
    // Closed first: the person's app gets the keys back before an open brings apps forward, and
    // the toast's check for a covered hub corner would count the panel.
    close()
    switch row {
    case .workspace(let workspace):
      hub.open(workspace)
    case .group(let group, let workspace):
      hub.open(workspace, group: group.id)
    case .command(.focusMode, _):
      hub.hideOthersOfActiveWorkspace()
    case .command(.newWorkspace, _):
      openWindow(id: "hub")
      NSApp.activate()
      hub.requestNewWorkspace()
    case .command(.captureSession, _):
      openWindow(id: "hub")
      NSApp.activate()
      hub.requestCapture(saveTo: nil)
    case .command(.openSettings, _):
      openSettings()
      NSApp.activate()
    case .command(.openSlashieWindow, _):
      openWindow(id: "hub")
      NSApp.activate()
    }
  }
}
