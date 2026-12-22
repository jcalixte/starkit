import AppKit

/// colorhunt.co/palette/fff2c6fff8deaac4f58ca9ff
enum Palette {
    static let fruit = NSColor(hex: 0xFFF2C6)

    /// Weighted so the bar's own luminance wins under `.behindWindow` blending: against a white
    /// desktop it leaves 5.7:1 behind `labelColor`.
    static let backing = NSColor(name: "starkit.backing") { appearance in
        appearance.isDark
            ? NSColor(white: 0, alpha: 0.55)
            : NSColor(white: 1, alpha: 0.5)
    }

    /// Not `secondaryLabelColor`: over this bar's backing that measures 3.9:1 against a bright
    /// desktop at 13pt. This is near 5:1.
    static let aside = NSColor(name: "starkit.aside") { appearance in
        appearance.isDark
            ? NSColor(white: 1, alpha: 0.75)
            : NSColor(white: 0, alpha: 0.7)
    }

    /// Weighted per appearance: cream heavy enough for light mode lifts a dark panel until white text
    /// has nothing left.
    static let wash = NSColor(name: "starkit.wash") { appearance in
        NSColor(hex: 0xFFF8DE, alpha: appearance.isDark ? 0.07 : 0.55)
    }

    static let edge = NSColor(name: "starkit.edge") { appearance in
        NSColor(hex: 0xAAC4F5, alpha: appearance.isDark ? 0.45 : 0.9)
    }

    static let accent = NSColor(hex: 0x8CA9FF)

    static let selection = NSColor(name: "starkit.selection") { appearance in
        NSColor(hex: 0x8CA9FF, alpha: appearance.isDark ? 0.30 : 0.45)
    }

    static let placeholder = NSColor(name: "starkit.placeholder") { appearance in
        appearance.isDark
            ? NSColor(hex: 0x8CA9FF, alpha: 0.75)
            : NSColor(hex: 0x8CA9FF).blended(withFraction: 0.35, of: .black) ?? NSColor(hex: 0x8CA9FF)
    }
}

extension NSAppearance {
    fileprivate var isDark: Bool { bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }
}

extension NSColor {
    /// `0xRRGGBB`, in sRGB.
    fileprivate convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
