import AppKit

/// The shape is Tabler's `carambola` (MIT). Transcribed as a path: `NSImage` reads an SVG only out
/// of a compiled asset catalog, and `build.sh` has no `actool` step.
enum Carambola {
    /// 18pt: the outline fills about four fifths of its box, which matches the height of the system
    /// symbols beside it.
    static func template(accessibilityDescription: String) -> NSImage {
        let image = image(box: 18, colour: .black)
        image.isTemplate = true
        image.accessibilityDescription = accessibilityDescription
        return image
    }

    /// `NSImage(size:flipped:drawingHandler:)` redraws the glyph at the backing scale of the screen
    /// it lands on, which `lockFocus` does not.
    static func image(box: CGFloat, colour: NSColor) -> NSImage {
        // Tabler strokes at 2 units in a 24-unit box; 1.6 matches the weight of the menu bar's own
        // glyphs.
        let pen = box * 1.6 / 24
        let glyph = centred(path(in: box, pen: pen), in: box)
        return NSImage(size: NSSize(width: box, height: box), flipped: false) { _ in
            colour.setStroke()
            glyph.stroke()
            return true
        }
    }

    static func fill(box: CGFloat, colour: NSColor) -> NSImage {
        let glyph = centred(path(in: box, pen: 0), in: box)
        return NSImage(size: NSSize(width: box, height: box), flipped: false) { _ in
            colour.setFill()
            glyph.fill()
            return true
        }
    }

    /// Centred on its ink instead of on its box, because Tabler's fruit sits low and slightly left
    /// inside its 24-unit box.
    private static func centred(_ path: NSBezierPath, in box: CGFloat) -> NSBezierPath {
        let ink = path.bounds
        path.transform(
            using: AffineTransform(
                translationByX: (box - ink.width) / 2 - ink.minX,
                byY: (box - ink.height) / 2 - ink.minY
            )
        )
        return path
    }

    /// Tabler's path data. `NSBezierPath` has no quadratic curve before macOS 14, so each becomes the
    /// cubic it is equal to: control points two thirds of the way from each end towards the
    /// quadratic's control point.
    private static func path(in box: CGFloat, pen: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        var cursor = CGPoint(x: 17.286, y: 21.09)
        path.move(to: cursor)

        func curve(_ cx: CGFloat, _ cy: CGFloat, _ ex: CGFloat, _ ey: CGFloat) {
            let control = CGPoint(x: cursor.x + cx, y: cursor.y + cy)
            let end = CGPoint(x: cursor.x + ex, y: cursor.y + ey)
            path.curve(
                to: end,
                controlPoint1: CGPoint(
                    x: cursor.x + 2 / 3 * (control.x - cursor.x),
                    y: cursor.y + 2 / 3 * (control.y - cursor.y)
                ),
                controlPoint2: CGPoint(
                    x: end.x + 2 / 3 * (control.x - end.x),
                    y: end.y + 2 / 3 * (control.y - end.y)
                )
            )
            cursor = end
        }
        func across(_ dx: CGFloat) {
            cursor.x += dx
            path.line(to: cursor)
        }

        curve(-1.69, 0.001, -5.288, -2.615)
        curve(-3.596, 2.617, -5.288, 2.616)
        curve(-2.726, 0, -0.495, -6.8)
        curve(-9.389, -6.775, 2.135, -6.775)
        across(0.076)
        curve(1.785, -5.516, 3.574, -5.516)
        curve(1.785, 0, 3.574, 5.516)
        across(0.076)
        curve(11.525, 0, 2.133, 6.774)
        curve(2.23, 6.802, -0.497, 6.8)
        path.close()

        // SVG counts y downwards, AppKit upwards. Half a pen width is spared on each side so the
        // stroke does not clip at the five points.
        var fit = AffineTransform(translationByX: pen / 2, byY: pen / 2)
        var flip = AffineTransform(scaleByX: (box - pen) / 24, byY: -(box - pen) / 24)
        flip.translate(x: 0, y: -24)
        fit.append(flip)
        path.transform(using: fit)

        path.lineWidth = pen
        path.lineJoinStyle = .round
        path.lineCapStyle = .round
        return path
    }
}
