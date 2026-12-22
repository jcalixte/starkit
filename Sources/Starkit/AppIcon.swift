import AppKit
import StarkitCore

/// Written as an `.iconset` of PNGs: `iconutil`, the only thing that writes `.icns`, reads a
/// directory of PNGs named its way.
enum AppIcon {
    /// Apple's icon grid: an 824-wide plate inside a 1024 canvas, cornered at 185.4. The margin is
    /// where macOS puts the icon's shadow.
    private static let plate: CGFloat = 824 / 1024
    private static let corner: CGFloat = 185.4 / 824

    /// Share of the plate the fruit fills. Filled, not stroked: at Finder's 16 pixels a stroke
    /// smears.
    private static let fruit: CGFloat = 0.74

    /// The names `iconutil` demands. Two pairs are pixel-identical (`16x16@2x` and `32x32`,
    /// `256x256@2x` and `512x512`); both are written, because `iconutil` fails on an incomplete set.
    private static let sizes: [(name: String, pixels: Int)] = [
        ("icon_16x16.png", 16),
        ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024),
    ]

    static func iconset(at directory: URL) throws(Refusal) -> URL {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw Refusal("Starkit could not make \(directory.path).", detail: "\(error)")
        }

        for (name, pixels) in sizes {
            guard let png = png(pixels: pixels) else {
                throw Refusal("Starkit could not draw its icon at \(pixels)px.")
            }
            do {
                try png.write(to: directory.appending(path: name), options: .atomic)
            } catch {
                throw Refusal("Starkit could not write \(name).", detail: "\(error)")
            }
        }
        return directory
    }

    /// sRGB is named explicitly: the display's own space would change the colours with the Mac that
    /// ran the build.
    private static func png(pixels: Int) -> Data? {
        guard
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil,
                width: pixels,
                height: pixels,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        draw(box: CGFloat(pixels))
        NSGraphicsContext.restoreGraphicsState()

        guard let image = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    /// A circular corner, not a continuous one: AppKit exposes that curve on `CALayer` only.
    private static func draw(box: CGFloat) {
        let side = box * plate
        let radius = side * corner
        Palette.accent.setFill()
        NSBezierPath(
            roundedRect: NSRect(
                x: (box - side) / 2,
                y: (box - side) / 2,
                width: side,
                height: side
            ),
            xRadius: radius,
            yRadius: radius
        ).fill()

        let glyph = side * fruit
        Carambola.fill(box: glyph, colour: Palette.fruit)
            .draw(
                in: NSRect(
                    x: (box - glyph) / 2,
                    y: (box - glyph) / 2,
                    width: glyph,
                    height: glyph
                )
            )
    }
}
