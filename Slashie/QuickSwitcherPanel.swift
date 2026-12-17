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
    // Opened by its hotkey, Slashie stays inactive, and a disabled tile's reason is its tooltip.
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

    // ⌘E is the Edit chip's shortcut, found by super. With a chip selected there is no Edit chip,
    // and the key mustn't reach Workspace › Edit Workspace, which edits the hub's selection.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
      super.performKeyEquivalent(with: event)
        || (event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command
          && event.charactersIgnoringModifiers == "e")
    }
  }
}

private struct QuickSwitcherView: View {
  let hub: Hub
  let close: () -> Void
  let fit: (CGFloat) -> Void

  @State private var query = ""
  @State private var selection: QuickSwitcher.Row.ID?
  /// The caret, or the text selected, in the search field.
  @State private var caret: TextSelection?
  /// Each tile's and chip's frame, for ↑↓ to find the chip rows as they wrap. Held by reference,
  /// so a frame that moves doesn't render the panel again and feed back into the layout.
  @State private var frames = Frames()
  /// The tiles' row, taller when its scroller shows.
  @State private var tilesHeight: CGFloat = 168
  /// The pointer when the panel opened or an arrow key last moved the selection. A tile that
  /// shows or scrolls under a still pointer reports a hover, which mustn't take the selection.
  @State private var keyedPointer = NSEvent.mouseLocation
  /// Read when the panel shows, not the hub's copy: the panel doesn't make Slashie active, which is
  /// when the hub reads it again.
  @State private var isAccessibilityGranted = Permission.accessibility.isGranted
  @FocusState private var isSearchFocused: Bool
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings

  private static let space = "switcher"

  private final class Frames {
    var byRow: [QuickSwitcher.Row.ID: CGRect] = [:]
  }

  private var results: QuickSwitcher.Results {
    QuickSwitcher.results(
      for: query, workspaces: hub.store.workspaces, active: hub.activeWorkspace,
      isAccessibilityGranted: isAccessibilityGranted)
  }

  var body: some View {
    let results = results
    VStack(alignment: .leading, spacing: 16) {
      searchRow(results)
      if results.rows.isEmpty {
        Text(verbatim: "No results for “\(query)”").foregroundStyle(.secondary)
      } else {
        if !results.workspaces.isEmpty { tiles(results.workspaces) }
        let editing = QuickSwitcher.workspaceToEdit(selection, in: results)
        if editing != nil || !results.chips.isEmpty {
          ScrollViewReader { proxy in
            ScrollView {
              Wrap(spacing: 8) {
                if let editing {
                  Button {
                    edit(editing)
                  } label: {
                    ChipLabel(
                      symbol: "display", name: "Edit \(editing.name)…", shortcut: nil,
                      isSelected: false
                    )
                  }
                  .buttonStyle(.plain)
                  .keyboardShortcut("e")
                }
                ForEach(results.groups) { row in
                  if case .group(let group, let workspace) = row {
                    chip(row, "display", "\(workspace.name) › \(group.name)", shortcut: nil)
                  }
                }
                ForEach(results.commands) { row in
                  if case .command(let command, _) = row {
                    chip(row, command.symbol, command.name, shortcut: command.shortcut)
                  }
                }
              }
            }
            // Many matching groups would push the panel past the bottom of the screen: the results
            // (tiles, the gap and chips) stay within 400 pt.
            .frame(maxHeight: results.workspaces.isEmpty ? 400 : 400 - tilesHeight - 16)
            .fixedSize(horizontal: false, vertical: true)
            .onChange(of: selection) { proxy.scrollTo(selection) }
          }
        }
      }
    }
    .padding(20)
    .frame(width: QuickSwitcherPanel.width, alignment: .leading)
    // The panel's own space: a window resize doesn't move the frames measured in it.
    .coordinateSpace(.named(Self.space))
    .background(HUDMaterial())
    .clipShape(.rect(cornerRadius: 26))
    .fixedSize(horizontal: false, vertical: true)
    .onGeometryChange(for: CGFloat.self, of: \.size.height, action: fit)
    .onAppear {
      selection = QuickSwitcher.firstSelection(in: results.rows)
      isSearchFocused = true
    }
    .onChange(of: query) { selection = QuickSwitcher.firstSelection(in: self.results.rows) }
  }

  private func searchRow(_ results: QuickSwitcher.Results) -> some View {
    HStack(spacing: 10) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: 18))
        .foregroundStyle(.secondary)
      TextField("Search workspaces, groups and commands", text: $query, selection: $caret)
        .textFieldStyle(.plain)
        .font(.system(size: 20))
        .focused($isSearchFocused)
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
          let direction: QuickSwitcher.Direction =
            switch press.key {
            case .leftArrow: .left
            case .rightArrow: .right
            case .upArrow: .up
            default: .down
            }
          let range: Range<String.Index>? =
            if case .selection(let range) = caret?.indices { range } else { nil }
          let hasModifier = !press.modifiers.isDisjoint(with: [.shift, .command, .option, .control])
          guard
            QuickSwitcher.arrowMovesSelection(
              direction, query: query, caret: range, hasModifier: hasModifier)
          else {
            return .ignored
          }
          selection = QuickSwitcher.move(selection, direction, in: results, frames: frames.byRow)
          keyedPointer = NSEvent.mouseLocation
          return .handled
        }
        .onKeyPress(.escape) {
          close()
          return .handled
        }
        .onSubmit { run(results.rows.first { $0.id == selection }) }
      Text(verbatim: "↩ Open · ⌘E Edit · esc Close")
        .font(.callout)
        .foregroundStyle(.secondary)
        .fixedSize()
    }
  }

  private func tiles(_ rows: [QuickSwitcher.Row]) -> some View {
    ScrollViewReader { proxy in
      ScrollView(.horizontal) {
        HStack(spacing: 14) {
          ForEach(rows) { row in
            if case .workspace(let workspace) = row { tile(row, workspace) }
          }
        }
      }
      .onChange(of: selection) { proxy.scrollTo(selection) }
    }
    .onGeometryChange(for: CGFloat.self, of: \.size.height) { tilesHeight = $0 }
  }

  private func tile(_ row: QuickSwitcher.Row, _ workspace: Workspace) -> some View {
    let isSelected = row.id == selection
    // A selected disabled tile keeps its fill and ring at full strength. Drawn outside the button,
    // as a disabled button dims its whole label, and the ring all but vanished against the tile.
    let cardOpacity = row.isEnabled || isSelected ? 1 : 0.5
    return selectable(row) {
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: -4) {
          ForEach(workspace.apps.prefix(4), id: \.item.id) { AppIcon(url: $0.app.url, size: 30) }
          if workspace.apps.count > 4 {
            Text(verbatim: "+\(workspace.apps.count - 4)")
              .font(.callout)
              .foregroundStyle(.secondary)
              .padding(.leading, 10)
          }
        }
        Spacer(minLength: 0)
        Text(workspace.name).font(.title3.weight(.semibold)).lineLimit(1)
        if let hotkey = workspace.hotkey {
          Text(hotkey.description).font(.subheadline).foregroundStyle(.secondary)
        }
      }
      .padding(14)
      .frame(width: 168, height: 168, alignment: .leading)
      .opacity(row.isEnabled ? 1 : 0.5)
      .contentShape(.rect(cornerRadius: 16))
    }
    .background(
      Color(isSelected ? .cardSelected : .card).opacity(cardOpacity), in: .rect(cornerRadius: 16)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 16)
        .strokeBorder(
          isSelected ? Color.accentColor : Color(.cardBorder), lineWidth: isSelected ? 2.5 : 1
        )
        .opacity(cardOpacity)
    }
    // Continuous, so a pointer resting on a tile when the panel opens selects it once it moves.
    // Chips don't select on hover: the Edit chip would go, and the chips move under the pointer.
    .onContinuousHover { phase in
      if case .active = phase, NSEvent.mouseLocation != keyedPointer {
        selection = row.id
      }
    }
    // Labelled from its content, VoiceOver read the "+<n>" overflow before the name.
    .accessibilityLabel(Text(verbatim: workspace.name))
    .accessibilityValue(workspace.hotkey?.description ?? "")
  }

  private func chip(_ row: QuickSwitcher.Row, _ symbol: String, _ name: String, shortcut: String?)
    -> some View
  {
    selectable(row) {
      ChipLabel(symbol: symbol, name: name, shortcut: shortcut, isSelected: row.id == selection)
        .opacity(row.isEnabled ? 1 : 0.5)
    }
  }

  /// A tile or chip: runs its row on a click, and reports its frame for ↑↓.
  private func selectable(_ row: QuickSwitcher.Row, label: () -> some View) -> some View {
    Button {
      run(row)
    } label: {
      label()
    }
    .buttonStyle(.plain)
    .disabled(!row.isEnabled)
    .help(row.disabledReason ?? "")
    .accessibilityHint(row.disabledReason ?? "")
    .accessibilityAddTraits(row.id == selection ? .isSelected : [])
    .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.space)) }) {
      frames.byRow[row.id] = $0
    }
    .id(row.id)
  }

  /// Brings the hub forward on `workspace`'s editor.
  private func edit(_ workspace: Workspace) {
    close()
    openWindow(id: "hub")
    NSApp.activate()
    // The Workspace menu's Edit is off behind a sheet: the sheet acts on the selected workspace.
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

private struct ChipLabel: View {
  let symbol: String
  let name: String
  let shortcut: String?
  let isSelected: Bool

  @State private var isHovered = false
  @Environment(\.isEnabled) private var isEnabled

  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: symbol)
      Text(name).lineLimit(1)
      if let shortcut { Text(shortcut).foregroundStyle(.secondary) }
    }
    .font(.callout)
    .padding(.horizontal, 12)
    .frame(height: 28)
    .background(
      isHovered && isEnabled ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.quaternary), in: .capsule
    )
    .overlay {
      if isSelected { Capsule().strokeBorder(Color.accentColor, lineWidth: 2) }
    }
    .contentShape(.capsule)
    .onHover { isHovered = $0 }
  }
}

/// Chips left to right, starting a new row where the next one doesn't fit.
private struct Wrap: Layout {
  let spacing: CGFloat

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let frames = frames(subviews, width: proposal.width ?? .infinity)
    return CGSize(
      width: proposal.width ?? frames.map(\.maxX).max() ?? 0,
      height: frames.map(\.maxY).max() ?? 0)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    for (subview, frame) in zip(subviews, frames(subviews, width: bounds.width)) {
      subview.place(
        at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
        proposal: ProposedViewSize(frame.size))
    }
  }

  private func frames(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
    var origin = CGPoint.zero
    var rowHeight: CGFloat = 0
    return subviews.map { subview in
      let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
      if origin.x > 0, origin.x + size.width > width {
        origin = CGPoint(x: 0, y: origin.y + rowHeight + spacing)
        rowHeight = 0
      }
      defer {
        origin.x += size.width + spacing
        rowHeight = max(rowHeight, size.height)
      }
      return CGRect(origin: origin, size: size)
    }
  }
}

private struct HUDMaterial: NSViewRepresentable {
  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = .hudWindow
    // Active although Slashie isn't: the panel doesn't activate it, and an inactive material
    // turns opaque.
    view.state = .active
    // The blur behind the window ignores SwiftUI's clip shape: only its own mask rounds it.
    let radius: CGFloat = 26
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
