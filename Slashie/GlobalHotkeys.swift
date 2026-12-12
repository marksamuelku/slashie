import Carbon.HIToolbox
import Observation
import os

private let log = Logger(subsystem: "dev.marksamuelku.Slashie", category: "hotkeys")

/// The workspaces' and the quick switcher's hotkeys, registered with Carbon: a Carbon hot key needs no Accessibility or
/// Input Monitoring grant, where an event tap or a global key monitor would.
@Observable @MainActor
final class GlobalHotkeys {
  enum Owner: Hashable {
    case workspace(Workspace.ID)
    case quickSwitcher
  }

  /// Owners whose saved hotkey didn't register: another app holds the combo.
  private(set) var taken: Set<Owner> = []
  @ObservationIgnored var onPress: (Owner) -> Void = { _ in }

  @ObservationIgnored private var registered:
    [Owner: (hotkey: Hotkey, number: UInt32, ref: EventHotKeyRef)] = [:]
  @ObservationIgnored private var nextNumber: UInt32 = 1
  @ObservationIgnored private var wanted: [Owner: Hotkey] = [:]
  @ObservationIgnored private var retry: Task<Void, Never>?

  // Tests run hosted in the app and build hubs of their own: they never take a combo
  // system-wide, so registering always succeeds there without reaching Carbon.
  private static let isLive = ProcessInfo.processInfo.environment["XCTestBundlePath"] == nil

  init() {
    guard Self.isLive else { return }
    var pressed = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    // The hub owns this for the app's whole life, so the unretained pointer never dangles.
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, context in
        var id = EventHotKeyID()
        GetEventParameter(
          event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
          MemoryLayout<EventHotKeyID>.size, nil, &id)
        guard let context else { return OSStatus(eventNotHandledErr) }
        let number = id.id
        MainActor.assumeIsolated {
          Unmanaged<GlobalHotkeys>.fromOpaque(context).takeUnretainedValue().press(number)
        }
        return noErr
      }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), nil)
  }

  /// Registers each hotkey that isn't registered yet, retrying taken ones, and lets go of every
  /// combo that neither a workspace in `workspaces` nor the quick switcher holds.
  func sync(_ workspaces: [Workspace], quickSwitcher: Hotkey?) {
    // Two workspaces with one id (a block copied in a hand edit) keep the first's combo.
    wanted = Dictionary(
      workspaces.compactMap { workspace in
        workspace.hotkey.map { (Owner.workspace(workspace.id), $0) }
      },
      uniquingKeysWith: { first, _ in first })
    wanted[.quickSwitcher] = quickSwitcher
    for (id, registration) in registered where wanted[id] != registration.hotkey {
      unregister(id)
    }
    registerWanted()
  }

  private func registerWanted() {
    taken = []
    for (id, hotkey) in wanted where registered[id] == nil {
      if !register(hotkey, for: id) { taken.insert(id) }
    }
    retry?.cancel()
    guard !taken.isEmpty else { return }
    // Carbon says nothing when the app holding a combo quits or lets it go, so a taken combo is
    // tried again on a timer. ponytail: polls every 10 s while any is taken.
    retry = Task { [weak self] in
      guard (try? await Task.sleep(for: .seconds(10))) != nil else { return }
      self?.registerWanted()
    }
  }

  /// Moves an owner to `hotkey`, or to none. Returns false when another app holds the combo;
  /// the old one then stays registered.
  func rebind(_ id: Owner, to hotkey: Hotkey?) -> Bool {
    if let hotkey, registered[id]?.hotkey != hotkey {
      let old = registered.removeValue(forKey: id)
      guard register(hotkey, for: id) else {
        if let old { registered[id] = old }
        return false
      }
      if let old { UnregisterEventHotKey(old.ref) }
    } else if hotkey == nil {
      unregister(id)
    }
    wanted[id] = hotkey
    taken.remove(id)
    return true
  }

  private func register(_ hotkey: Hotkey, for id: Owner) -> Bool {
    guard Self.isLive else { return true }
    let number = nextNumber
    nextNumber += 1
    var ref: EventHotKeyRef?
    // Exclusive, so another app that registered the combo the same way refuses it here.
    let status = RegisterEventHotKey(
      hotkey.keyCode, hotkey.modifiers, EventHotKeyID(signature: Self.signature, id: number),
      GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &ref)
    guard status == noErr, let ref else {
      log.info("Could not register \(hotkey, privacy: .public): \(status)")
      return false
    }
    registered[id] = (hotkey, number, ref)
    return true
  }

  private func unregister(_ id: Owner) {
    if let registration = registered.removeValue(forKey: id) {
      UnregisterEventHotKey(registration.ref)
    }
  }

  private func press(_ number: UInt32) {
    if let id = registered.first(where: { $0.value.number == number })?.key { onPress(id) }
  }

  // "SLSH": tags the hot key events this app registered.
  private static let signature: OSType = 0x534C_5348
}
