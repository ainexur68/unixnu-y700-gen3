// SPDX-License-Identifier: BSD-2-Clause-Patent
// The windows of the panel and the handle.
import Combine
import SwiftUI

/// Never makes this program the active one. The handle never takes the focus. The panel does while it is open, as Control Center does: macOS draws Liquid Glass whole (the bent edge, its light, shadow and colours)
/// only in the window that has the focus, and flat and grey in every other. The app below stays in front and gets the focus back when the panel closes.
final class Quiet: NSPanel {
    var focus = false, waited = 0.0, escape: () -> Void = {}
    override var canBecomeKey: Bool { focus && level != Preview.under }     // under the wallpaper somebody else is working: never, whoever asks
    fileprivate var waiting: NSObjectProtocol?
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_: Any?) { escape() }
    init(_ level: NSWindow.Level) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        self.level = level
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }
}
final class FirstTap<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
}
/// The glass under an open page, the system's own view. Small as a tile it is no rounder than that.
final class Sheet: NSGlassEffectView {
    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        cornerRadius = min(Look.sheet, size.width / 2, size.height / 2)
    }
}
private final class Down: NSView { override var isFlipped: Bool { true } }      // counts from the top, so that what is in it stays when the glass grows
/// The whole window; a tap beside the card closes it. Every page is a view of its own that stays, one of them seen: turning to one builds and measures nothing.
/// The glass of a tile grows into its page and back. Only that one piece of glass changes its size; the page lies on it in its whole size from the beginning and is uncovered.
final class Deck: NSView {
    struct Made { let face: Face, host: NSView, sheet: Sheet?; var high: CGFloat = 0 }
    private let model: Model, ground: () -> AnyView
    private(set) var made: [Model.Page: Made] = [:]
    private var listening: [AnyCancellable] = [], turns = 0
    private(set) var places: [Model.Page: CGRect] = [:]                 // where the tiles with a page are, in the room
    private(set) var page: Model.Page?, from = Model.Page.tiles         // from: the tile the open page came out of
    init(_ model: Model, ground: @escaping () -> AnyView = { AnyView(Blur()) }) {
        self.model = model
        self.ground = ground
        super.init(frame: .zero)
        wantsLayer = true
        listening = [model.$page.sink { [weak self] in self?.turn(to: $0) }, model.$now.sink { [weak self] new in
            guard let self, let page, let face = made[page]?.face else { return }
            face.now = new
        }]
    }
    required init?(coder _: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
    override func mouseDown(with _: NSEvent) {}
    override func mouseUp(with event: NSEvent) { if hitTest(superview?.convert(event.locationInWindow, from: nil) ?? .zero) === self { model.wish(.close) } }
    /// The room for the card, at the right under the menu bar.
    private var room: CGRect { let wide = max(1, min(Look.width, bounds.width - 24)); return CGRect(x: bounds.width - 12 - wide, y: 12, width: wide, height: max(200, bounds.height - 24)) }
    private func whole(_ one: Made) -> CGRect { CGRect(x: room.minX, y: room.minY, width: room.width, height: max(1, min(one.high, room.height))) }
    override func setFrameSize(_ size: NSSize) { super.setFrameSize(size); made.values.forEach(put) }
    private func put(_ one: Made) {
        one.host.frame = one.sheet == nil ? room : CGRect(origin: .zero, size: room.size)
        one.sheet?.frame = whole(one)
    }
    private func make(_ page: Model.Page) -> Made {
        if let one = made[page] { return one }
        let face = Face(page, model.now), glass = model.glass, sheet = glass && page != .tiles ? Sheet() : nil
        let host = FirstTap(rootView: Leaf(model: model, face: face, ground: !glass || page == .tiles ? .solid(ground()) : .sheet,
                                           placed: { [weak self] in self?.places[$0] = $1 }, high: { [weak self] in self?.high(page, $0) }))
        host.sizingOptions = []
        if let sheet {
            let down = Down()
            down.wantsLayer = true
            down.layer!.masksToBounds = true
            down.addSubview(host)
            sheet.contentView = down
        }
        let one = Made(face: face, host: host, sheet: sheet), top = sheet ?? host
        made[page] = one
        put(one)
        top.isHidden = true
        addSubview(top)
        return one
    }
    private func high(_ page: Model.Page, _ new: CGFloat) {
        guard var one = made[page], one.high != new else { return }
        one.high = new
        made[page] = one
        if way?.page != page { put(one) }
    }
    func turn(to new: Model.Page) {
        if new == page { return }
        if page == .tiles { from = new }
        let next = make(new), old = page.flatMap { made[$0] }, tile = places[from].map { $0.offsetBy(dx: room.minX, dy: room.minY) }, moves = model.moves && window?.isVisible == true && (new == .tiles || page == .tiles)
        page = new
        turns += 1
        let turn = turns
        if next.face.now != model.now { next.face.now = model.now }
        arrive()                                                        // what was still on its way
        (next.sheet ?? next.host).isHidden = false
        next.host.layoutSubtreeIfNeeded()
        guard moves, let tile, let sheet = next.sheet ?? old?.sheet, let page = next.sheet == nil ? old : made[new] else {
            old.map(hide)
            next.host.alphaValue = 1; next.sheet?.alphaValue = 1
            return put(made[new]!)
        }
        let opens = next.sheet != nil, start = opens ? tile : whole(page)
        if opens { old.map(hide); sheet.alphaValue = 1 }
        way = Way(page: page.face.page, sheet: sheet, from: start, to: opens ? nil : tile)
        show(0)
        link = displayLink(target: self, selector: #selector(tick))     // every picture of the display, also at 120 Hz
        link!.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link!.add(to: .main, forMode: .common)
        DispatchQueue.main.asyncAfter(deadline: .now() + Look.change * 2) { [weak self] in if let self, turn == self.turns { self.arrive() } }     // whatever becomes of the display
    }
    /// The glass on its way. to: nil when it grows to the whole page, which may still become higher.
    private struct Way { let page: Model.Page, sheet: Sheet, from: CGRect, to: CGRect?; var began: Double? }
    private var way: Way?, link: CADisplayLink?
    @objc private func tick(_ link: CADisplayLink) {
        guard let now = way else { return arrive() }
        let began = now.began ?? link.timestamp, passed = link.targetTimestamp - began, pace = 2 * Double.pi / Look.change
        way!.began = began
        if passed > Look.change * 1.5 { return arrive() }
        show(1 - (1 + pace * passed) * exp(-pace * passed))             // a spring that does not swing, as SwiftUI's .smooth
    }
    private func show(_ done: Double) {
        guard let way, let page = made[way.page] else { return }
        let to = way.to ?? whole(page)
        func between(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * done }
        way.sheet.frame = CGRect(x: between(way.from.minX, to.minX), y: between(way.from.minY, to.minY), width: between(way.from.width, to.width), height: between(way.from.height, to.height))
        page.host.alphaValue = way.to == nil ? done : 1 - done
        if way.to != nil { made[.tiles]?.host.alphaValue = done; way.sheet.alphaValue = min(1, (1 - done) * 4) }     // nearly there, the tile below shows through
    }
    /// The panel is off screen: finish at once instead of keeping the display link alive.
    func finishTransition() { arrive() }
    private func arrive() {
        link?.invalidate()
        link = nil
        guard let now = way else { return }
        show(1)
        way = nil
        if now.to != nil, let page = made[now.page] { hide(page) }
    }
    private func hide(_ one: Made) { (one.sheet ?? one.host).isHidden = true }
}
struct Blur: NSViewRepresentable {
    func makeNSView(context _: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .menu
        view.blendingMode = .behindWindow
        view.state = .active
        let edge = Look.sheet, side = edge * 2 + 1
        let mask = NSImage(size: NSSize(width: side, height: side), flipped: false) { NSColor.black.setFill(); NSBezierPath(roundedRect: $0, xRadius: edge, yRadius: edge).fill(); return true }
        mask.capInsets = NSEdgeInsets(top: edge, left: edge, bottom: edge, right: edge)
        mask.resizingMode = .stretch
        view.maskImage = mask
        return view
    }
    func updateNSView(_: NSVisualEffectView, context _: Context) {}
}

/// Glass, unless the person asked for solid (hidden setting: defaults write local.tablet-controls Look solid). What Reduce Transparency and Increase Contrast ask for the system does in its glass by itself.
func glassNow(_ store: UserDefaults = .standard) -> Bool { store.string(forKey: "Look") != "solid" }
extension Quiet {
    /// Above the touch keyboard, whose own bubbles reach three levels over its window. The panel needs no typing, so it may lie over the keyboard and have its full height.
    static let overKeyboard = NSWindow.Level(Int(CGWindowLevelForKey(.assistiveTechHighWindow)) + 4)
    /// The panel's window: clear, over the whole of `place`, so that a tap beside the card closes it.
    static func panel(_ model: Model, _ place: NSRect, level: NSWindow.Level = overKeyboard, focus: Bool = true) -> Quiet {
        let new = Quiet(level)
        new.backgroundColor = .clear
        new.ignoresMouseEvents = false                                  // said aloud, a window gets the taps on its clear parts too
        new.contentView = Deck(model)
        new.focus = focus
        new.escape = { [weak model] in model?.wish(.close) }
        new.setFrame(place, display: false)
        return new
    }
    /// The focus comes from the window server a moment later, and only then is the glass whole; the panel is seen from then on, or at the latest after `patience`.
    func appear(_ way: Opening, patience: Double = 0.1) {
        ignoresMouseEvents = false
        alphaValue = 0
        orderFrontRegardless()
        if canBecomeKey { makeKey() }
        if !canBecomeKey || isKeyWindow { return reveal(way) }
        let start = ProcessInfo.processInfo.systemUptime
        waiting = NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: self, queue: nil) { [weak self] _ in MainActor.assumeIsolated { self?.reveal(way, after: start) } }
        DispatchQueue.main.asyncAfter(deadline: .now() + patience) { [weak self] in if self?.waiting != nil { self?.reveal(way, after: start) } }
    }
    private func reveal(_ way: Opening, after start: Double? = nil) {
        waiting.map(NotificationCenter.default.removeObserver)
        waiting = nil
        waited = start.map { ProcessInfo.processInfo.systemUptime - $0 } ?? 0
        guard isVisible else { return }
        contentView?.layoutSubtreeIfNeeded()
        alphaValue = way == .fade ? 0 : 1
        switch way {
        case .still: break
        case .fade: NSAnimationContext.runAnimationGroup { $0.duration = way.takes; self.animator().alphaValue = 1 }
        case .slide:                                                    // moved by the window server, whatever this program does meanwhile
            let move = CABasicAnimation(keyPath: "transform.translation.y")
            move.fromValue = 10; move.toValue = 0; move.duration = way.takes; move.timingFunction = CAMediaTimingFunction(name: .easeOut)
            contentView?.layer?.add(move, forKey: "open")
        }
    }
    /// Goes through all pages once, so that they are built and the window server has drawn each: for a moment on the screen, but as good as invisible, and no tap meets it.
    /// Ends early when its task is cancelled, because the panel is being opened.
    @MainActor func warm(_ model: Model) async {
        if isVisible { return }
        model.moves = false
        ignoresMouseEvents = true
        alphaValue = 0.01
        orderFrontRegardless()
        for page in [.tiles] + pages(model.now) + [.tiles] {
            model.page = page
            CATransaction.flush()
            await pause(0.05)
            if Task.isCancelled { return }
        }
        orderOut(nil)
    }
    /// Should the system hand taps on clear parts to what is below after all, a breath of black keeps them here.
    func keepTaps() {
        if isVisible, NSWindow.windowNumber(at: NSPoint(x: frame.minX + 8, y: frame.midY), belowWindowWithWindowNumber: 0) != windowNumber { backgroundColor = NSColor(white: 0, alpha: 0.01) }
    }
    /// Below the menu bar; without one, the whole screen.
    static func place(on screen: NSScreen) -> NSRect {
        return panelPlace(screen.visibleFrame)
    }
}
func builtInScreen() -> NSScreen? {
    NSScreen.screens.first { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber).map { CGDisplayIsBuiltin($0.uint32Value) != 0 } ?? false } ?? NSScreen.main
}

// Reserve screenshot's ~344pt system notification lane plus margin; real window excludes it.
func panelPlace(_ visible: CGRect) -> CGRect {
    var result = visible
    if visible.width >= 780 { result.size.width -= 360 }
    return result
}
