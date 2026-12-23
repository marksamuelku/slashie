import SwiftUI

/// The quick switcher's floating panel. Non-activating: it takes the keys without bringing Slashie
/// or its windows forward, so the app the person was in stays frontmost.
@MainActor final class QuickSwitcherPanel {
  fileprivate static let width: CGFloat = 680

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
    // Opened by its hotkey, Slashie stays inactive, and a disabled row's reason is its tooltip.
    panel.allowsToolTipsWhenApplicationIsInactive = true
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
        fit: { [weak self] height in DispatchQueue.main.async { self?.fit(height: height) } }))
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

  fileprivate final class KeyPanel: NSPanel {
    // A borderless panel refuses key status by default, and with it the search field's keys.
    override var canBecomeKey: Bool { true }

    // ⌘E is the selected workspace row's Edit shortcut, found by super. With a group or command
    // selected there is no Edit button, and the key mustn't reach Workspace › Edit Workspace,
    // which edits the hub's selection.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
      super.performKeyEquivalent(with: event)
        || (event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command
          && event.charactersIgnoringModifiers == "e")
    }
  }
}

struct QuickSwitcherView: View {
  let hub: Hub
  let close: () -> Void
  let fit: (CGFloat) -> Void

  @State private var query = ""
  /// An input method or accent key holds text in the search field that `query` doesn't have yet.
  @State private var isComposing = false
  @State private var selection: QuickSwitcher.Row.ID?
  /// The pointer when the panel opened, an arrow key last moved the selection, or the query last
  /// changed. A row that shows or scrolls under a still pointer reports a hover, which mustn't
  /// take the selection.
  @State private var keyedPointer = NSEvent.mouseLocation
  /// Read when the panel shows, not the hub's copy: the panel doesn't make Slashie active, which is
  /// when the hub reads it again.
  @State private var isAccessibilityGranted = Permission.accessibility.isGranted
  @FocusState private var isSearchFocused: Bool
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings

  private static let rowHeight: CGFloat = 44
  private static let searchLabel = "Search workspaces, groups and commands"

  private var rows: [QuickSwitcher.Row] {
    QuickSwitcher.results(
      for: query, workspaces: hub.store.workspaces, active: hub.activeWorkspace,
      isAccessibilityGranted: isAccessibilityGranted)
  }

  var body: some View {
    let rows = rows
    ScrollViewReader { proxy in
      VStack(alignment: .leading, spacing: 16) {
        searchRow(rows, proxy)
        if rows.isEmpty {
          Text(verbatim: "No results for “\(query)”").foregroundStyle(.secondaryText)
        } else {
          let editing = QuickSwitcher.workspaceToEdit(selection, in: rows)
          ScrollView {
            VStack(spacing: 0) {
              ForEach(rows) { row($0, editing: editing) }
            }
          }
          .frame(maxHeight: Self.rowHeight * 8)
          .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(20)
      .frame(width: QuickSwitcherPanel.width, alignment: .leading)
      .background(PanelMaterial(material: .sheet, radius: 26))
      .clipShape(.rect(cornerRadius: 26))
      .fixedSize(horizontal: false, vertical: true)
      .onGeometryChange(for: CGFloat.self, of: \.size.height, action: fit)
      .onAppear {
        select(QuickSwitcher.firstSelection(in: rows, for: query), proxy)
        isSearchFocused = true
      }
      .onChange(of: query) {
        select(QuickSwitcher.firstSelection(in: self.rows, for: query), proxy)
      }
    }
  }

  /// Selects a row without the pointer and scrolls it into view. A hover sets `selection` alone:
  /// scrolling a half-hidden row under the pointer would move the list while the person scrolls it.
  private func select(_ id: QuickSwitcher.Row.ID?, _ proxy: ScrollViewProxy) {
    selection = id
    keyedPointer = NSEvent.mouseLocation
    // On the next turn: a changed query's rows aren't laid out yet, and the scroll would go by the
    // old ones.
    DispatchQueue.main.async { proxy.scrollTo(id) }
  }

  private func searchRow(_ rows: [QuickSwitcher.Row], _ proxy: ScrollViewProxy) -> some View {
    HStack(spacing: 10) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: 18))
        .foregroundStyle(.secondary)
      TextField(Self.searchLabel, text: $query, prompt: Text(verbatim: ""))
        .textFieldStyle(.plain)
        .accessibilityLabel(Self.searchLabel)
        // Not a styled prompt: with one, the field's text drops 1 pt once VoiceOver or another
        // accessibility client reads it.
        .background(alignment: .leading) {
          if query.isEmpty && !isComposing {
            Text(Self.searchLabel)
              .foregroundStyle(.secondaryText)
              .accessibilityHidden(true)
          }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSText.didChangeNotification)) {
          // Every window's text fields send this.
          guard let editor = $0.object as? NSTextView,
            editor.window is QuickSwitcherPanel.KeyPanel
          else { return }
          // A cancelled composition still counts as marked here, with its text already gone.
          isComposing = editor.hasMarkedText() && !editor.string.isEmpty
          // Cancelling a composition that replaced the whole query doesn't update it.
          if editor.string.isEmpty { query = "" }
        }
        .font(.system(size: 20))
        .focused($isSearchFocused)
        // ←→ aren't handled: they stay with the field's caret.
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
          select(
            QuickSwitcher.move(
              selection, press.key == .upArrow ? .up : .down, in: rows, for: query), proxy)
          return .handled
        }
        .onKeyPress(.escape) {
          close()
          return .handled
        }
        // A ↩ still held from the window before this one mustn't run anything here.
        .onKeyPress(keys: [.return, "\u{3}"], phases: .repeat) { _ in .handled }
        .onSubmit { run(rows.first { $0.id == selection }) }
      Text(verbatim: QuickSwitcher.longestHint)
        .hidden()
        .overlay(alignment: .trailing) {
          Text(verbatim: QuickSwitcher.hint(for: rows.first { $0.id == selection }))
            .foregroundStyle(.secondaryText)
        }
        .font(.callout)
        .fixedSize()
    }
  }

  /// `editing`: the selected workspace, which ⌘E edits.
  private func row(_ row: QuickSwitcher.Row, editing: Workspace?) -> some View {
    let isSelected = row.id == selection
    let (name, shortcut): (String, String?) =
      switch row {
      case .workspace(let workspace): (workspace.name, workspace.hotkey?.description)
      case .group(let group, let workspace): ("\(workspace.name) › \(group.name)", nil)
      case .command(let command, _): (command.name, command.shortcut)
      }
    return HStack(spacing: 0) {
      runButton(row) {
        HStack(spacing: 10) {
          icon(row)
            .foregroundStyle(.secondary)
            .frame(width: 24, height: 24)
          Text(name).lineLimit(1)
          Spacer(minLength: 8)
        }
        .padding(.leading, 12)
      }
      .accessibilityHint(row.disabledReason ?? "")
      .accessibilityValue(shortcut ?? "")
      .accessibilityAddTraits(isSelected ? .isSelected : [])
      if isSelected, let workspace = editing {
        Button {
          edit(workspace)
        } label: {
          Text(verbatim: "⌘E Edit")
            .font(.callout)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(.quaternary, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .keyboardShortcut("e")
        .accessibilityLabel(Text(verbatim: "Edit \(workspace.name)"))
      }
      // The Edit button sits between the name and the hotkey, so the hotkey runs the row too.
      runButton(row) {
        Text(shortcut ?? "")
          .font(.callout)
          .foregroundStyle(.secondaryText)
          .padding(.leading, 10)
          .padding(.trailing, 12)
      }
      .accessibilityHidden(true)
    }
    .frame(height: Self.rowHeight)
    // A selected disabled row keeps its fill and ring at full strength: only its content dims.
    .background(
      isSelected ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6)
    )
    .overlay {
      if isSelected {
        RoundedRectangle(cornerRadius: 6).strokeBorder(Color.accentColor, lineWidth: 2)
      }
    }
    // Continuous, so a pointer resting on a row when the panel opens selects it once it moves.
    .onContinuousHover { phase in
      if case .active = phase, row.isSelectable, NSEvent.mouseLocation != keyedPointer {
        selection = row.id
      }
    }
    .id(row.id)
  }

  /// Part of `row`, running it on a click. Dimmed when the row is disabled, which leaves the Edit
  /// button between the two parts at full strength: a disabled workspace can still be edited.
  private func runButton(_ row: QuickSwitcher.Row, label: () -> some View) -> some View {
    Button {
      run(row)
    } label: {
      label()
        .frame(maxHeight: .infinity)
        .contentShape(.rect)
        .opacity(row.isEnabled ? 1 : 0.5)
    }
    .buttonStyle(.plain)
    .disabled(!row.isEnabled)
    .help(row.disabledReason ?? "")
  }

  @ViewBuilder private func icon(_ row: QuickSwitcher.Row) -> some View {
    switch row {
    case .workspace(let workspace):
      if let app = workspace.apps.first(where: \.item.isEnabled)?.app {
        AppIcon(url: app.url, size: 24)
      } else {
        Image(systemName: workspace.icon)
          .foregroundStyle(workspace.iconColor?.color ?? .secondary)
      }
    case .group: Image(systemName: "square.stack")
    case .command(let command, _): Image(systemName: command.symbol)
    }
  }

  /// Brings the hub forward on `workspace`'s editor.
  private func edit(_ workspace: Workspace) {
    close()
    openWindow(id: "hub")
    NSApp.bringForward()
    // With a sheet up, the window behind it would change to another workspace's editor.
    if !hub.isPresenting { hub.edit(workspace.id) }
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
      NSApp.bringForward()
      hub.requestNewWorkspace()
    case .command(.captureSession, _):
      openWindow(id: "hub")
      NSApp.bringForward()
      hub.requestCapture(saveTo: nil)
    case .command(.openSettings, _):
      openSettings()
      NSApp.bringForward()
    case .command(.openSlashieWindow, _):
      openWindow(id: "hub")
      NSApp.bringForward()
    }
  }
}

/// The background of a borderless panel, with its corners rounded.
struct PanelMaterial: NSViewRepresentable {
  let material: NSVisualEffectView.Material
  let radius: CGFloat

  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = material
    // Active although Slashie isn't: the panel doesn't activate it, and an inactive material
    // turns opaque.
    view.state = .active
    // The blur behind the window ignores SwiftUI's clip shape: only its own mask rounds it.
    view.maskImage = NSImage(
      size: NSSize(width: radius * 2 + 1, height: radius * 2 + 1), flipped: false
    ) { rect in
      NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
      return true
    }
    view.maskImage?.capInsets = NSEdgeInsets(
      top: radius, left: radius, bottom: radius, right: radius)
    return view
  }

  func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
