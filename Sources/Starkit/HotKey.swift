import AppKit
import Carbon.HIToolbox
import StarkitCore

/// `RegisterEventHotKey`, because a `CGEventTap` needs an Accessibility grant that macOS can
/// revoke on its own. Carbon does not arbitrate between applications: two processes asking for ⌃⌘K
/// both get `noErr`, so losing the chord cannot be detected.
@MainActor
final class HotKey {
    /// A key position instead of a letter, so the chord follows the physical key across layouts.
    private static let key = UInt32(kVK_ANSI_K)
    private static let modifiers = UInt32(controlKey | cmdKey)

    /// `'STRK'` as an `OSType`.
    private static let signature = OSType(0x5354_524B)

    private let onPress: () -> Void
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
    }

    func register() throws(Refusal) {
        var wanted = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        // A C function pointer captures nothing, so `self` travels as the user-data pointer,
        // unretained: the delegate owns this object for the life of the process.
        let installed = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, _, context in
                guard let context else { return OSStatus(eventNotHandledErr) }
                let hotKey = Unmanaged<HotKey>.fromOpaque(context).takeUnretainedValue()
                // Carbon dispatches this on the main run loop.
                MainActor.assumeIsolated { hotKey.onPress() }
                return noErr
            },
            1,
            &wanted,
            Unmanaged.passUnretained(self).toOpaque(),
            &handler
        )
        guard installed == noErr else {
            throw Refusal("Starkit could not listen for ⌃⌘K (Carbon error \(installed)).")
        }

        let registered = RegisterEventHotKey(
            Self.key,
            Self.modifiers,
            EventHotKeyID(signature: Self.signature, id: 1),
            GetEventDispatcherTarget(),
            0,
            &reference
        )
        // Fires only when Starkit registers twice: a second process asking for the same chord is
        // given it.
        guard registered != eventHotKeyExistsErr else {
            throw Refusal("Starkit is already holding ⌃⌘K.")
        }
        guard registered == noErr else {
            throw Refusal("Starkit could not take ⌃⌘K (Carbon error \(registered)).")
        }
    }
}
