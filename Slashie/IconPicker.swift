import SwiftUI

/// The workspace's icon tile; clicking it offers the other symbols and the icon colours.
struct IconPicker: View {
  @Binding var icon: String
  @Binding var color: IconColor?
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
      WorkspaceIconTile(icon: icon, color: color, size: size, symbolSize: size * 0.45)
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
        choices.onReceive(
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
        choices
          .focusable()
          .focusEffectDisabled()
          .focused($isGridFocused)
          .onAppear { isGridFocused = true }
          .onKeyPress(keys: [.upArrow, .downArrow]) { _ in .handled }
      }
    }
  }

  private var choices: some View {
    IconChoices(icon: $icon, color: $color) { presentation = nil }
  }
}

/// The popover's symbols and, under them, the icon colours. A view of its own so that a colour
/// picked with the popover open redraws it.
private struct IconChoices: View {
  @Binding var icon: String
  @Binding var color: IconColor?
  let dismiss: () -> Void

  var body: some View {
    VStack(spacing: 10) {
      LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 4), count: 6), spacing: 4) {
        ForEach(Workspace.icons, id: \.symbol) { symbol, label in
          Button {
            icon = symbol
            dismiss()
          } label: {
            Image(systemName: symbol)
              .frame(width: 32, height: 32)
              .background(
                symbol == icon ? Color(.card) : .clear, in: .rect(cornerRadius: 6)
              )
              .foregroundStyle(symbol == icon ? color?.color ?? .accentColor : .primary)
              .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(label)
          .accessibilityAddTraits(symbol == icon ? .isSelected : [])
        }
      }
      Divider()
      HStack(spacing: 4) {
        swatch(nil, label: "Default")
        ForEach(IconColor.allCases, id: \.self) { swatch($0, label: $0.label) }
      }
    }
    .fixedSize()
    .padding(12)
  }

  private func swatch(_ choice: IconColor?, label: String) -> some View {
    Button {
      color = choice
    } label: {
      Image(systemName: choice == nil ? "circle.slash" : "circle.fill")
        .font(.system(size: 18))
        .foregroundStyle(choice?.color ?? .secondary)
        .frame(width: 32, height: 32)
        .overlay {
          if choice == color {
            Circle().strokeBorder(.primary, lineWidth: 2).padding(2)
          }
        }
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .help(label)
    .accessibilityLabel(label)
    .accessibilityAddTraits(choice == color ? .isSelected : [])
  }
}
