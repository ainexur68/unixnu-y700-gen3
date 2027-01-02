// SPDX-License-Identifier: BSD-2-Clause-Patent
// Turning the picture. Turner, held() and Screen are Turn Screen's (../turn-screen/main.swift), word for word.
import AppKit

let ways = [0, 90, 180, 270]

/// What to do with one reading. Pure, for the test: a turn only on a change, so a turn by hand holds until the tablet is held another way.
struct Turner {
    var locked: Bool
    var last: Int?
    mutating func step(held: Int?) -> Int? {
        guard let held, ways.contains(held), held != last else { return nil }
        last = held
        return locked ? nil : held
    }
    mutating func unlock() { locked = false; last = nil }   // the next reading counts as a change
}

func held() -> Int? {
    var value: Int32 = -1, size = MemoryLayout<Int32>.size
    return sysctlbyname("kern.tb321fu_motion", &value, &size, nil, 0) == 0 ? Int(value) : nil
}

/// The system's own display settings framework; nil when it is not as expected.
final class Screen {
    private let manager: NSObject?
    init() {
        Bundle(path: "/System/Library/PrivateFrameworks/MonitorPanel.framework")?.load()
        manager = (NSClassFromString("MPDisplayMgr") as? NSObject.Type)?.init()
    }
    private var display: NSObject? {
        let all = manager?.value(forKey: "displays") as? [NSObject]
        return all?.first { ($0.value(forKey: "isBuiltIn") as? Bool) == true } ?? all?.first
    }
    var way: Int? { (display?.value(forKey: "orientation") as? NSNumber)?.intValue }
    func turn(to way: Int) {
        guard let display, self.way != way else { return }
        let set = NSSelectorFromString("setOrientation:")
        guard display.responds(to: set), let code = display.method(for: set) else { return }
        unsafeBitCast(code, to: (@convention(c) (NSObject, Selector, Int32) -> Void).self)(display, set, Int32(way))
    }
}

/// The desktop must be active, unlocked, and visible. All three events can arrive in either order.
struct TurnVisibility {
    var active = true, awake = true, unlocked = true
    var visible: Bool { active && awake && unlocked }
}

/// Turns the picture when the tablet is held another way. Locked or away, no clock runs at all.
final class Turning {
    let screen = Screen()
    private let store: UserDefaults
    private var turner: Turner, timer: Timer?
    private var visible = false, restored = false, sensorSeen = false
    /// False while the old Turn Screen still runs: two programs must not turn one picture.
    var allowed: () -> Bool = { true }

    init(store: UserDefaults) {
        self.store = store
        turner = Turner(locked: store.bool(forKey: "Locked"), last: nil)
    }
    var locked: Bool { turner.locked }
    var there: Bool { held() != nil }

    @discardableResult func setVisible(_ on: Bool) -> Bool {
        guard visible != on else { return false }
        visible = on
        if on, !restored {
            restored = true
            if turner.locked, allowed(), let kept = store.object(forKey: "Way") as? Int, ways.contains(kept) { screen.turn(to: kept) }
        }
        clock()
        return true
    }
    private func clock() {
        timer?.invalidate()
        timer = nil
        guard visible, !turner.locked else { return }
        // Read once on return. Keep last: a manual rotation stays until the physical orientation changes.
        let reading = held()
        sensorSeen = sensorSeen || reading != nil
        guard sensorSeen else { return }
        if let way = turner.step(held: reading), allowed() { screen.turn(to: way) }
        let new = Timer(timeInterval: 0.4, repeats: true) { [weak self] firing in
            guard let self, self.timer === firing, self.visible, !self.turner.locked,
                  let way = self.turner.step(held: held()), self.allowed() else { return }
            self.screen.turn(to: way)
        }
        new.tolerance = 0.1
        RunLoop.main.add(new, forMode: .common)
        timer = new
    }
    func lock(_ on: Bool) {
        guard on != turner.locked else { return }
        if on { turner.locked = true } else { turner.unlock() }
        store.set(on, forKey: "Locked")
        store.set(screen.way, forKey: "Way")
        clock()
    }
    /// By hand. It holds until the tablet is held another way, or for good when locked.
    func quarter(_ by: Int) {
        guard allowed(), let now = screen.way else { return }
        let way = (now + by) % 360
        screen.turn(to: way)
        store.set(way, forKey: "Way")
    }
}
