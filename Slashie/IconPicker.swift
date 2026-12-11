import SwiftUI

/// The workspace's icon tile; clicking it offers the other symbols.
struct IconPicker: View {
  @Binding var icon: String
  let size: CGFloat

  @State private var isPresented = false
  @FocusState private var isGridFocused: Bool

  var body: some View {
    Button {
      isPresented = true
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
    .popover(isPresented: $isPresented) {
      LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 4), count: 6), spacing: 4) {
        ForEach(Workspace.icons, id: \.symbol) { symbol, label in
          Button {
            icon = symbol
            isPresented = false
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
      // A popover takes no key focus of its own: without it, ↑ and ↓ reach the hub sidebar behind
      // it, which selects another workspace and closes the picker with the editor.
      .focusable()
      .focusEffectDisabled()
      .focused($isGridFocused)
      .onAppear { isGridFocused = true }
      .onKeyPress(keys: [.upArrow, .downArrow]) { _ in .handled }
    }
  }
}
