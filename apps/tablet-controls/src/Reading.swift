// SPDX-License-Identifier: BSD-2-Clause-Patent
// Everything the panel shows, as plain values, and everything one can ask of it. No system calls here, so that the pictures and the tests can make them up.
import Foundation

struct Reading: Equatable {
    struct Rotation: Equatable { var locked = false, follows = true }                  // follows: the kernel knows how the tablet is held
    struct Keyboard: Equatable {
        var running = true, shown = false
        var mode = 0, layout = 0                                                       // docked, floating, split; comfortable, pro
        var automatic = true, stayAway = true, handle = true, words = true, clicks = true
    }
    struct Pin: Equatable { var on = false, lockOnSleep = true, rescued = false }
    struct Charge: Equatable { var state: Charging, trouble = "" }
    struct Rays: Equatable {
        struct App: Equatable, Identifiable { var id: String, name: String, on: Bool }
        var apps: [App] = []
    }
    var rotation: Rotation?, keyboard: Keyboard?, pin: Pin?, charge: Charge?
    var full: Int?                              // seconds of full speed left; nil: this kernel has no such switch
    var cover: Bool?                            // sleeps when the cover closes; nil: no such switch, or this person may not set it
    var curve: Int?                             // debug.tb321fu_curve
    var rays: Rays?                             // nil: the graphics driver has no such list
    var addons: [AddOn] = []
    var power: Power?, degrees: Double?
    var metrics = Metrics()
    var acSleep: ACSleepStatus?
    var acStandbyEnabled = false
    var version = ""
    var note = ""                               // one line when something did not work
    var handle = HandleMode.automatic
}
enum HandleMode: Int, CaseIterable { case automatic, always, never }

enum Wish: Equatable {
    case close
    case rotationLock(Bool), turn(Int)
    case keyboardShown(Bool), keyboardSet(KeyboardSetting), keyboardRunning(Bool), keyboardRestart, keyboardAllow
    case lockNow, pinWindow, lockOnSleep(Bool)
    case limit(Int), passthrough(Bool), acSleep(Bool)
    case full(Int)
    case cover(Bool)
    case rays(String, Bool)
    case addon(String, on: Bool), addonSet(String, key: String, AddOn.Value), addonTile(String, Bool), addonAllow(String), addonRemove(String)
    case handle(HandleMode)
}
/// The keyboard's settings, by the words its own program already listens to (handleRemoteCommand in OPDKeyboardPanel.swift).
enum KeyboardSetting: Equatable {
    case mode(Int), layout(Int), automatic(Bool), stayAway(Bool), handle(Bool), words(Bool), clicks(Bool)
    var command: String {
        func on(_ name: String, _ value: Bool) -> String { name + (value ? ":on" : ":off") }
        switch self {
        case .mode(let n): return ["docked", "floating", "split"][min(max(n, 0), 2)]
        case .layout(let n): return n == 1 ? "landscape:pro" : "landscape:comfort"
        case .automatic(let v): return on("autopopup", v)
        case .stayAway(let v): return on("extsilence", v)
        case .handle(let v): return on("capsule", v)
        case .words(let v): return on("quicktype", v)
        case .clicks(let v): return on("sound", v)
        }
    }
}

extension Reading {
    /// The panel answers a finger at once; the next real reading, a moment later, has the last word.
    mutating func expect(_ wish: Wish) {
        switch wish {
        case .rotationLock(let on): rotation?.locked = on
        case .keyboardShown(let on): keyboard?.shown = on
        case .keyboardRunning(let on): keyboard?.running = on; if !on { keyboard?.shown = false }
        case .keyboardRestart: keyboard?.shown = false
        case .keyboardSet(let setting):
            switch setting {
            case .mode(let n): keyboard?.mode = n
            case .layout(let n): keyboard?.layout = n
            case .automatic(let v): keyboard?.automatic = v
            case .stayAway(let v): keyboard?.stayAway = v
            case .handle(let v): keyboard?.handle = v
            case .words(let v): keyboard?.words = v
            case .clicks(let v): keyboard?.clicks = v
            }
        case .lockOnSleep(let on): pin?.lockOnSleep = on
        case .limit(let n): charge?.state.own = n
        case .passthrough(let on): charge?.state.passthrough = on
        case .full(let n): full = n
        case .cover(let on): cover = on
        case .rays(let id, let on): if let i = rays?.apps.firstIndex(where: { $0.id == id }) { rays?.apps[i].on = on }
        case .addon(let id, let on): if let i = addons.firstIndex(where: { $0.id == id }) { addons[i].on = on; addons[i].running = on }
        case .addonTile(let id, let on): if let i = addons.firstIndex(where: { $0.id == id }) { addons[i].tile = on }
        case .addonRemove(let id): addons.removeAll { $0.id == id }
        case .addonSet(let id, let key, let value):
            if let i = addons.firstIndex(where: { $0.id == id }), let k = addons[i].settings.firstIndex(where: { $0.key == key }) { addons[i].settings[k].value = value }
        case .handle(let mode): handle = mode
        case .close, .turn, .keyboardAllow, .lockNow, .pinWindow, .addonAllow, .acSleep: break
        }
    }
}

/// The tiles in their order. What this tablet does not have is not there. Plugins have a page; one of them has a tile here only when the person wants it.
enum Tile: Hashable {
    case rotation, turn, keyboard, automatic, charge, full, lock, cover, rays, plugins, addon(String)
}
func tiles(_ r: Reading) -> [Tile] {
    var all: [Tile] = []
    if let rotation = r.rotation { all += rotation.follows ? [.rotation, .turn] : [.turn] }
    if r.keyboard != nil { all += [.keyboard, .automatic] }
    if r.charge != nil { all.append(.charge) }
    if r.full != nil { all.append(.full) }
    if r.pin != nil { all.append(.lock) }
    if r.cover != nil { all.append(.cover) }
    if r.rays != nil { all.append(.rays) }
    return all + (r.addons.isEmpty ? [] : [.plugins]) + r.addons.filter(\.tile).map { .addon($0.id) }
}
/// Two in a row; a last one alone gets the whole width.
func rows(_ all: [Tile]) -> [[Tile]] { stride(from: 0, to: all.count, by: 2).map { Array(all[$0..<min($0 + 2, all.count)]) } }

/// The line on the plugins' tile: what is wrong, or how many are on.
func pluginsLine(_ all: [AddOn]) -> String {
    if let one = all.first(where: { $0.on && !$0.running }) { return "\(one.title) does not run" }
    if let one = all.first(where: { $0.on && !$0.missing.isEmpty }) { return "\(one.title) needs a permission" }
    let on = all.filter(\.on).count
    return on == 0 ? (all.count == 1 ? "Off" : "All off") : on == all.count ? (on == 1 ? "On" : "All on") : "\(on) of \(all.count) on"
}

/// "1:05"
func clock(_ seconds: Int) -> String { "\(seconds / 60):" + String(format: "%02d", seconds % 60) }

// Presentation-only: retain original availability and action routing.
func tileGroups(_ r: Reading) -> [(title: String, tiles: [Tile])] {
    let all = tiles(r)
    let display = all.filter { [.rotation, .turn, .keyboard, .automatic].contains($0) }
    let power = all.filter { [.charge, .full, .lock, .cover].contains($0) }
    let advanced = all.filter { !display.contains($0) && !power.contains($0) }
    return [("Display & input",display),("Power & security",power),("Advanced",advanced)].filter { !$0.1.isEmpty }
}
