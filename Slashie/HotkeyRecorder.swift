import Carbon.HIToolbox
import SwiftUI

/// Records, changes and clears one workspace's hotkey.
struct HotkeyRecorder: View {
  let workspace: Workspace
  let hub: Hub

  @State private var id = UUID()
  @State private var monitor: Any?
  @State private var problem: String?
  @Environment(\.controlActiveState) private var controlActiveState

  var body: some View {
    VStack(alignment: .trailing, spacing: 4) {
      HStack(spacing: 4) {
        // Clicking it again while it listens keeps it listening: the click's mouse-down ends the
        // recording and its release starts a new one. Esc cancels.
        Button(action: startRecording) {
          Text(label)
            .font(workspace.hotkey == nil || monitor != nil ? .bodySm : .monoSm)
            .foregroundStyle(
              Color(workspace.hotkey == nil && monitor == nil ? .onSurfaceVariant : .neutralText)
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Color(.surfaceContainer), in: .rect(cornerRadius: 6))
            .overlay(
              RoundedRectangle(cornerRadius: 6)
                .strokeBorder(Color(monitor == nil ? .outlineVariant : .primary))
            )
        }
        .buttonStyle(.plain)
        .help(monitor == nil ? "Click to record a new hotkey" : "Press esc to cancel")
        .accessibilityLabel(
          Text(
            verbatim: monitor == nil
              ? "Hotkey for \(workspace.name): \(label)" : "Type hotkey for \(workspace.name)"))
        if workspace.hotkey != nil && monitor == nil {
          Button("Clear Hotkey", systemImage: "xmark.circle.fill") {
            problem = nil
            _ = hub.setHotkey(nil, for: workspace.id)
          }
          .labelStyle(.iconOnly)
          .buttonStyle(.plain)
          .foregroundStyle(Color(.onSurfaceVariant))
          .help("Clear Hotkey")
          .accessibilityLabel(Text(verbatim: "Clear hotkey for \(workspace.name)"))
        }
      }
      if let message = problem ?? (hub.hotkeys.taken.contains(workspace.id) ? takenMessage : nil) {
        Label(message, systemImage: "exclamationmark.triangle")
          .font(.bodySm)
          .foregroundStyle(Color(.warning))
      }
    }
    .onChange(of: controlActiveState) { if controlActiveState != .key { stopRecording() } }
    // Another recorder started listening: this one stops, so one combo lands in one place.
    .onChange(of: hub.hotkeyListener?.id) { if hub.hotkeyListener?.id != id { stopRecording() } }
    .onDisappear(perform: stopRecording)
  }

  private var label: String {
    if monitor != nil { return "Type Hotkey…" }
    return workspace.hotkey?.description ?? "Record Hotkey"
  }

  private let takenMessage = "Taken by another app"

  private func startRecording() {
    problem = nil
    hub.hotkeyListener = Hub.HotkeyListener(id: id, record: record)
    monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { event in
      // A click anywhere ends the recording and goes through, so the person can type in the
      // field they clicked instead of every key being taken for a combo.
      if event.type == .leftMouseDown {
        stopRecording()
        return event
      }
      if Int(event.keyCode) == kVK_Escape,
        event.modifierFlags.isDisjoint(with: [.command, .option, .control])
      {
        stopRecording()
        return nil
      }
      guard let hotkey = Hotkey(event) else {
        problem = "Use at least two of ⌃, ⌥ and ⌘."
        return nil
      }
      record(hotkey)
      return nil
    }
  }

  private func record(_ hotkey: Hotkey) {
    problem =
      switch hub.setHotkey(hotkey, for: workspace.id) {
      case .usedBy(let name)?: "\(hotkey) is already used by \(name)."
      case .taken?: "\(hotkey) is \(takenMessage.lowercased())."
      case nil: nil
      }
    stopRecording()
  }

  private func stopRecording() {
    guard let monitor else { return }
    NSEvent.removeMonitor(monitor)
    self.monitor = nil
    if hub.hotkeyListener?.id == id { hub.hotkeyListener = nil }
  }
}
