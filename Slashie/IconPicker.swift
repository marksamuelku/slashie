import SwiftUI

/// The workspace's icon tile; clicking it offers the other symbols.
struct IconPicker: View {
  @Binding var icon: String
  let size: CGFloat

  @State private var presentation: Presentation?
  @FocusState private var isGridFocused: Bool
  @State private var escapeMonitor: Any?

  /// A text field that loses focus to the picker gets it back with all its text selected, so the
  /// next key would replace the name. The arrows only move its caret, so it keeps the focus.
  private enum Presentation: Identifiable {
    case keepingTextFieldFocus, takingFocus
    var id: Self { self }
  }

  var body: some View {
    Button {
      presentation =
        NSApp.keyWindow?.firstResponder is NSText ? .keepingTextFieldFocus : .takingFocus
    } label: {
      Image(systemName: icon)
        .font(.system(size: size * 0.45))
        .foregroundStyle(Color(.primary))
        .frame(width: size, height: size)
        .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(.outlineVariant)))
    }
    .buttonStyle(.plain)
    .help("Change Icon")
    .accessibilityLabel("Change Icon")
    // The presentation is passed in rather than read from state: a popover over a sheet reads
    // the value from before the click.
    .popover(item: $presentation) { presentation in
      switch presentation {
      case .keepingTextFieldFocus:
        // Tab moves focus out of the field with the picker still open, and the arrows would
        // reach the sidebar again.
        grid.onReceive(
          NotificationCenter.default.publisher(for: NSControl.textDidEndEditingNotification)
        ) { _ in self.presentation = nil }
        // Esc goes to the field, and from there to the hub window, which reverts the name. The
        // person pressed it for the picker, so the picker takes it.
        .onAppear {
          escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.charactersIgnoringModifiers == "\u{1b}" else { return event }
            MainActor.assumeIsolated { self.presentation = nil }
            return nil
          }
        }
        .onDisappear {
          if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
          escapeMonitor = nil
        }
      case .takingFocus:
        // A popover takes no key focus of its own: without it, ↑ and ↓ reach the hub sidebar
        // behind it, which selects another workspace and closes the picker with the editor.
        grid
          .focusable()
          .focusEffectDisabled()
          .focused($isGridFocused)
          .onAppear { isGridFocused = true }
          .onKeyPress(keys: [.upArrow, .downArrow]) { _ in .handled }
      }
    }
  }

  private var grid: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 4), count: 6), spacing: 4) {
      ForEach(Workspace.icons, id: \.symbol) { symbol, label in
        Button {
          icon = symbol
          presentation = nil
        } label: {
          Image(systemName: symbol)
            .frame(width: 32, height: 32)
            .background(
              symbol == icon ? Color(.secondaryContainer) : .clear, in: .rect(cornerRadius: 6)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
      }
    }
    .padding(12)
  }
}
