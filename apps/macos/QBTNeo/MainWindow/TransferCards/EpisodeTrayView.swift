import AppKit

/// The panel behind an expanded group's episodes. The panel and the pointer
/// to the group's card are one outline, filled and stroked once.
@MainActor
final class EpisodeTrayView: NSView, NSCollectionViewElement {
    static let pointerHeight: CGFloat = 9
    private static let pointerWidth: CGFloat = 22

    private var pointerX: CGFloat = 0 {
        didSet { if pointerX != oldValue { needsDisplay = true } }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    override func setFrameSize(_ newSize: NSSize) {
        if newSize != frame.size { needsDisplay = true }
        super.setFrameSize(newSize)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    /// Clicks go to the collection view behind the panel.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func apply(_ layoutAttributes: NSCollectionViewLayoutAttributes) {
        pointerX = (layoutAttributes as? EpisodeTrayAttributes)?.pointerX ?? 0
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = Self.outline(in: bounds.insetBy(dx: 0.5, dy: 0.5), pointerX: pointerX)
        NSColor.quinarySystemFill.setFill()
        path.fill()
        NSColor.separatorColor.setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    /// The rounded panel with a pointer at `pointerX` on its top edge (flipped coordinates).
    private static func outline(in rect: CGRect, pointerX: CGFloat) -> NSBezierPath {
        let radius = TransferCardMetrics.cornerRadius
        let top = rect.minY + pointerHeight
        let half = pointerWidth / 2
        let corner = { (x: CGFloat, y: CGFloat) in NSPoint(x: x, y: y) }
        let path = NSBezierPath()
        path.move(to: corner(rect.minX, rect.maxY - radius))
        path.appendArc(from: corner(rect.minX, top), to: corner(pointerX - half, top), radius: radius)
        path.appendArc(from: corner(pointerX - half, top), to: corner(pointerX, rect.minY), radius: 3)
        path.appendArc(from: corner(pointerX, rect.minY), to: corner(pointerX + half, top), radius: 2)
        path.appendArc(from: corner(pointerX + half, top), to: corner(rect.maxX, top), radius: 3)
        path.appendArc(from: corner(rect.maxX, top), to: corner(rect.maxX, rect.maxY), radius: radius)
        path.appendArc(from: corner(rect.maxX, rect.maxY), to: corner(rect.minX, rect.maxY), radius: radius)
        path.appendArc(from: corner(rect.minX, rect.maxY), to: corner(rect.minX, top), radius: radius)
        path.close()
        return path
    }
}
