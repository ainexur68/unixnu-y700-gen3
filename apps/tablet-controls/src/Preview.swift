// SPDX-License-Identifier: BSD-2-Clause-Patent
// The panel with made-up readings, over the desktop, for a while. It switches nothing, writes nothing, asks no service, starts no part and needs no permission; it may run beside the installed panel.
//   tablet-controls --preview [--seconds 20] [--light | --dark] [--glass | --solid] [--opening still|slide|fade] [--page tiles|busy|trouble|keyboard|pin|charging|ray-tracing|plugins|plugin|more|pin-window|handle|button|glass] [--pattern]
//   --pattern puts lines and colours behind it; page glass: Apple's plain glass beside ours, see GlassCheck.swift
//   tablet-controls --compare [--rounds 6]   glass and solid in turn: opening, page changes, something moving behind; about a minute, nobody touches the tablet
//   --under   puts the windows below the wallpaper, where nobody sees them (for tests on a Mac that is in use)
import SwiftUI

extension Reading {
    static func example() -> Reading {
        var r = Reading()
        r.rotation = .init()
        r.keyboard = .init()
        r.pin = .init(on: true)
        r.charge = .init(state: Charging("limit 80 (own 80, macOS 0 flags 0x0), passthrough 0, keep asleep 1; hold limit, confirmed paused, firmware paused; sent 1 acknowledged 1 refused 0 lost 0; 80 %, status 3, online 1, battery 0 mA out, port 5000 mV 980 mA, 3100 cC")!)
        r.full = 0; r.curve = 2; r.degrees = 31; r.cover = false
        r.power = Power("round 9, port 5000 mV 980 mA 4900 mW, battery 4100 mV 0 mA 0 mW out, sum 4900 mW, charge 5200000 uAh, 8012 per 10000, online 1, valid 1fff")
        let lamp: [String: Any] = ["Title": "Reading lamp", "Symbol": "lamp.desk", "Line": "Switches the lamp beside the tablet when it gets dark.", "Domain": "local.example", "Permissions": ["Bluetooth", "Location"],
                                   "Settings": [["Key": "light", "Title": "Brightness", "Usual": 1.0, "Least": 0.2, "Most": 3.0, "Step": 0.1], ["Key": "warm", "Title": "Warm light in the evening", "Usual": true]]]
        let clock: [String: Any] = ["Title": "Chimes", "Symbol": "bell", "Line": "Rings at the full hour.", "Domain": "local.example2"]
        for (id, tile, on) in [("Chimes", clock, false), ("Lamp", lamp, true)] {
            if var one = AddOn(id: id, tile: tile, agent: ["Label": "local.example." + id], stored: { _, _ in nil }) { one.on = on; one.running = on; for i in one.permissions.indices { one.permissions[i].given = true }; r.addons.append(one) }
        }
        r.version = "Tablet Controls 1.0, macOS 27.3, kernel 985A591C"
        return r
    }
    static func busy() -> Reading {
        var r = example()
        r.rotation!.locked = true; r.keyboard!.shown = true; r.full = 103; r.cover = true; r.addons = []
        r.rays = .init(apps: [.init(id: "a", name: "Chess Royal", on: true), .init(id: "b", name: "Blender", on: true), .init(id: "c", name: "Zed", on: false)])
        return r
    }
    static func trouble() -> Reading {
        var r = example()
        r.keyboard!.running = false; r.pin = .init(on: false, rescued: true); r.note = "Not switched: Operation not permitted"; r.addons[1].permissions[0].given = false; r.addons[1].tile = true; r.curve = 0
        return r
    }
}

enum Preview {
    static let pages: [String: Model.Page] = ["tiles": .tiles, "busy": .tiles, "trouble": .tiles, "keyboard": .keyboard, "pin": .pin, "charging": .charge, "ray-tracing": .rays, "plugins": .plugins, "plugin": .addon("Lamp"), "more": .more]
    static func model(_ page: String, glass: Bool) -> Model {
        let model = Model()
        model.glass = glass
        model.take(page == "busy" || page == "ray-tracing" ? .busy() : page == "trouble" ? .trouble() : .example())
        model.page = pages[page] ?? .tiles
        return model
    }
    /// The window for a page, not on the screen yet.
    @MainActor static func window(_ page: String, glass: Bool, dark: Bool?, _ place: NSRect, level: NSWindow.Level, close: @escaping () -> Void) -> NSWindow {
        let window: NSWindow
        switch page {
        case "pin-window":
            window = pinWindow(preview: true)
            window.setFrameTopLeftPoint(NSPoint(x: place.midX - window.frame.width / 2, y: place.maxY - 16))
        case "handle", "button":
            let look: HandleLook = page == "button" ? .button : .bar, size = Handle.size(look), new = Quiet(level), view = Handle(look, glass: glass)
            new.backgroundColor = .clear
            new.ignoresMouseEvents = false
            view.open = close
            new.contentView = view
            new.setFrame(NSRect(x: place.maxX - size.width, y: place.minY + place.height * 0.72 - size.height / 2, width: size.width, height: size.height), display: false)
            window = new
        case "glass":
            let new = Quiet(level), size = GlassCheck.size
            new.backgroundColor = .clear
            new.contentView = FirstTap(rootView: GlassCheck())
            new.focus = true
            new.escape = close
            new.setFrame(NSRect(x: (place.midX - size.width / 2).rounded(), y: (place.midY - size.height / 2).rounded(), width: size.width, height: size.height), display: false)
            window = new
        default:
            let model = model(page, glass: glass)
            model.ask = { if $0 == .close { close() } }                 // everything else changes only the picture
            window = Quiet.panel(model, place, level: level)
        }
        window.level = level
        window.appearance = dark.map { NSAppearance(named: $0 ? .darkAqua : .aqua)! }
        return window
    }
    static let alone = ["pin-window", "handle", "button", "glass"]
    /// Lines and colours behind a window, one level below it.
    @MainActor static func pattern(behind one: NSWindow, _ frame: NSRect, dark: Bool?) -> NSWindow {
        let new = Quiet(NSWindow.Level(one.level.rawValue - 1))
        new.isOpaque = true
        new.appearance = one.appearance
        new.contentView = NSHostingView(rootView: Pattern(dark: dark ?? (NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)))
        new.setFrame(frame, display: true)
        return new
    }
    static let under = NSWindow.Level(Int(CGWindowLevelForKey(.minimumWindow)) + 2)

    static func run(_ words: [String]) -> Never {
        func after(_ word: String) -> String? { words.firstIndex(of: word).flatMap { $0 + 1 < words.count ? words[$0 + 1] : nil } }
        func wrong(_ text: String) -> Never { print(text); exit(1) }
        setvbuf(stdout, nil, _IOLBF, 0)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        guard let screen = builtInScreen() else { wrong("no screen: run it as the person who is logged in") }
        let level: NSWindow.Level = words.contains("--under") ? under : Quiet.overKeyboard, place = Quiet.place(on: screen)
        if words.contains("--compare") {
            guard let rounds = Int(after("--rounds") ?? "6"), (1...20).contains(rounds) else { wrong("--rounds 1 to 20") }
            Task { @MainActor in await Compare(level: level, place: place).run(rounds); exit(0) }
        } else {
            let page = after("--page") ?? "tiles"
            guard pages[page] != nil || alone.contains(page) else { wrong("pages: " + (pages.keys.sorted() + alone).joined(separator: ", ")) }
            guard let seconds = Double(after("--seconds") ?? "20"), (1...600).contains(seconds) else { wrong("--seconds 1 to 600") }
            let opening = after("--opening").flatMap(Opening.init)
            let glass = words.contains("--glass") || (glassNow() && !words.contains("--solid"))
            Task { @MainActor in
                let dark = words.contains("--dark") ? true : words.contains("--light") ? false : nil, one = window(page, glass: glass, dark: dark, place, level: level) { exit(0) }
                let back = page == "glass" || words.contains("--pattern") ? pattern(behind: one, page == "glass" ? one.frame : place, dark: dark) : nil
                back?.orderFrontRegardless()
                if let quiet = one as? Quiet { quiet.appear(opening ?? .wanted(nil, glass: glass, reduceMotion: false)) } else { one.orderFrontRegardless() }
                await pause(0.4)
                (one as? Quiet)?.keepTaps()
                print("preview: \(page), \(glass ? "glass" : "solid"), \(Int(seconds)) s, window \(one.windowNumber)" + (one.backgroundColor == .clear ? "" : ", taps kept by a breath of black")
                    + (one is Quiet && one.canBecomeKey ? one.isKeyWindow ? String(format: ", the focus came after %.0f ms", (one as! Quiet).waited * 1000) : ", WITHOUT the focus: the glass is flat" : ""))
                if page == "glass" { print("Left: Apple's plain glass, right: ours. Both alike? Then a difference to a Mac is the driver's.") }
                await pause(seconds)
                exit(0)
            }
        }
        app.run()
        exit(0)
    }
}
