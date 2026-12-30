import AppKit

extension NSImage {
    /// 菜单栏图标，造型与 App 图标一致：日食光环加一颗「钻石」光点。
    static let statusIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> NSBezierPath {
                NSBezierPath(ovalIn: NSRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
            }
            NSColor.black.setFill()
            circle(8.4, 8.4, 6.9).fill()
            // 挖空月亮，并在光点周围留一圈空隙，小尺寸下两者才分得开。
            NSGraphicsContext.current?.compositingOperation = .clear
            circle(7.8, 7.8, 4.9).fill()
            circle(13.6, 13.6, 3.5).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            circle(13.6, 13.6, 2.4).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Eclipse"
        return image
    }()
}
