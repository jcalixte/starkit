import ServiceManagement

/// Nothing here is cached: the registration can change behind the process's back, in System Settings
/// or by the bundle moving, so every read asks macOS again.
enum LoginItem {
    enum State {
        case on
        case off
        /// Also what a switch turned off in System Settings looks like: macOS keeps the registration
        /// and disables it.
        case awaitingApproval
        case lost

        var isOn: Bool { self == .on }

        var note: String? {
            switch self {
            case .on, .off: nil
            case .awaitingApproval: "waiting on approval in System Settings"
            case .lost: "macOS cannot find the bundle"
            }
        }

        var menuTitle: String {
            note.map { "Start at Login — \($0)" } ?? "Start at Login"
        }
    }

    static var state: State {
        switch SMAppService.mainApp.status {
        case .enabled: .on
        case .notRegistered: .off
        case .requiresApproval: .awaitingApproval
        case .notFound: .lost
        // An unknown status is treated as `.lost`: registering again is the repair for both.
        @unknown default: .lost
        }
    }

    static func set(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            report(
                "Start at Login: could not turn it \(enabled ? "on" : "off") — "
                    + error.localizedDescription
            )
        }
    }

    static func flip() {
        let state = state
        if state == .awaitingApproval {
            SMAppService.openSystemSettingsLoginItems()
        } else {
            set(!state.isOn)
        }
    }
}
