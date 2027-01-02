// SPDX-License-Identifier: BSD-2-Clause-Patent
// The rules, with made-up values: logic FOLDER-OF-THE-ADD-ON STAND-IN-FOR-LAUNCHCTL
import AppKit
import Combine

func check(_ right: Bool, _ what: String, line: UInt = #line) { if !right { print("WRONG at \(line): \(what)"); exit(1) } }
func chargeText(_ own: Int, _ way: Int, _ more: String = "3100 cC") -> String {
    "limit \(own) (own \(own), macOS 0 flags 0x0), passthrough \(way), keep asleep 1; hold no, confirmed charging, firmware not asked; sent 1 acknowledged 1 refused 0 lost 0; 63 %, status 1, online 1, battery -900 mA out, port 5000 mV 2000 mA, " + more
}
@main struct Logic {
    static func main() {
        let ac = ACPowerProfile("Battery Power:\n sleep 2\n displaysleep 1\nAC Power:\n sleep 10\n displaysleep 10\n")
        check(ac?.acSleep == 10 && ac?.batterySleep == 2 && ac?.acDisplay == 10 && ac?.batteryDisplay == 1,"AC four-value parse")
        check(ACPowerProfile("Battery Power:\n sleep 2\nAC Power:\n sleep 1\n displaysleep 2\n") == nil,"AC missing fields rejected")
        if let ac { let command=ACSleepControl.guardedCommand(target:0,before:ac) ?? "";check(command.hasSuffix("/usr/bin/pmset -c sleep 0") && command.contains("-v A=10 -v B=2 -v C=10 -v D=1"),"AC guarded command changes only charger system sleep") }
        // the kernel's texts
        let power = Power("round 9, port 5000 mV 980 mA 4900 mW, battery 4100 mV -120 mA -492 mW out, sum 4408 mW, charge 5200000 uAh, 8012 per 10000, online 1, valid 1fff")
        check(power.map { abs($0.watts - 4.408) < 0.001 && $0.percent == 80.12 && $0.online } == true, "power")
        check(Power("") == nil && Power("round 0, port 0 mV 0 mA 0 mW, battery 0 mV 0 mA 0 mW out, sum 0 mW, charge 0 uAh, 0 per 10000, online 0, valid 0") == nil, "power before the first reading")
        check(Power("round 9, sum -20 mW, charge 1 uAh, 5000 per 10000, online 0") == nil, "power below nothing")
        check(batteryDegrees(chargeText(80, 0)) == 31 && batteryDegrees(chargeText(80, 0, "0 cC")) == nil && batteryDegrees(chargeText(80, 0, "99999 cC")) == nil && batteryDegrees("") == nil, "degrees")
        check(Charging(chargeText(80, 1)).map { $0.own == 80 && $0.passthrough } == true, "charging")
        check(clock(103) == "1:43" && clock(5) == "0:05" && clock(120) == "2:00", "clock")

        // waiting: as long as asked, not longer; ended at once when cancelled, also when that comes first
        let waited = DispatchSemaphore(value: 0)
        Task.detached {
            func took(_ work: () async -> Void) async -> Double { let from = DispatchTime.now().uptimeNanoseconds; await work(); return Double(DispatchTime.now().uptimeNanoseconds - from) / 1e9 }
            let whole = await took { await pause(0.2) }
            check(whole >= 0.2 && whole < 1, "pause took \(whole)")
            let long = Task { await pause(30) }
            let cut = await took { await pause(0.05); long.cancel(); await long.value }
            check(cut < 5, "a cancelled pause took \(cut)")
            let early = await took { let t = Task { withUnsafeCurrentTask { $0!.cancel() }; await pause(30) }; await t.value }
            check(early < 5, "a pause cancelled before it began took \(early)")
            waited.signal()
        }
        check(waited.wait(timeout: .now() + 20) == .success, "pause never ended")

        // turning, as in Turn Screen
        var t = Turner(locked: false, last: nil)
        check(t.step(held: 270) == 270 && t.step(held: 270) == nil && t.step(held: -1) == nil && t.step(held: 0) == 0, "turner")
        t.locked = true; check(t.step(held: 90) == nil, "turner locked"); t.unlock(); check(t.step(held: 90) == 90, "turner unlocked")

        // Desktop visibility: either lock, session loss or display sleep must stop rotation,
        // and an out-of-order notification cannot restart it before all three are true.
        var visibility = TurnVisibility()
        check(visibility.visible, "visible desktop")
        visibility.unlocked = false; check(!visibility.visible, "lock alone")
        visibility.awake = false; visibility.active = false
        visibility.unlocked = true; check(!visibility.visible, "unlock before wake")
        visibility.awake = true; check(!visibility.visible, "wake before session")
        visibility.active = true; check(visibility.visible, "all back")
        visibility.awake = false; check(!visibility.visible, "display only sleep")
        visibility.awake = true; check(visibility.visible, "display only wake")
        // A manual 270 turn survives a pause if the sensor has not changed.
        var resumed = Turner(locked: false, last: nil)
        check(resumed.step(held: 90) == 90, "initial physical pose")
        check(resumed.step(held: 90) == nil, "same pose after manual turn and pause")
        check(resumed.step(held: nil) == nil && resumed.step(held: 180) == 180, "transient read then changed pose")

        // which tiles
        var r = Reading()
        check(tiles(r).isEmpty, "nothing there, no tiles")
        r.rotation = .init(follows: false); check(tiles(r) == [.turn], "no motion sensor")
        r.rotation = .init(); r.keyboard = .init(); r.full = 0; r.pin = .init(); r.charge = .init(state: Charging(chargeText(0, 0))!)
        check(tiles(r) == [.rotation, .turn, .keyboard, .automatic, .charge, .full, .lock], "all but the add-on and rays")
        check(rows(tiles(r)).map(\.count) == [2, 2, 2, 1], "rows")
        check(tileGroups(r).flatMap { $0.tiles } == tiles(r), "groups retain all available tiles in order")
        r.rays = .init(); check(tiles(r).last == .rays, "rays")
        r.cover = false; check(tiles(r).suffix(3) == [.lock, .cover, .rays], "cover beside the lock"); r.expect(.cover(true)); check(r.cover == true, "cover answered at once"); r.cover = nil

        // a finger is answered at once, and only what it asked for
        let before = r
        r.expect(.rotationLock(true)); r.expect(.keyboardSet(.mode(2))); r.expect(.keyboardSet(.clicks(false))); r.expect(.limit(80)); r.expect(.passthrough(true)); r.expect(.full(120)); r.expect(.lockOnSleep(false))
        check(r.rotation!.locked && r.keyboard!.mode == 2 && !r.keyboard!.clicks && r.keyboard!.words && r.charge!.state.own == 80 && r.charge!.state.passthrough && r.full == 120 && !r.pin!.lockOnSleep, "expect")
        r = before; r = before; r.expect(.keyboardRestart); check(r.keyboard?.running == before.keyboard?.running && r.keyboard?.shown != true, "restart"); r = before; for wish in [Wish.close, .turn(90), .lockNow, .pinWindow, .keyboardAllow] { r.expect(wish) }; check(r == before, "expect changes nothing else")

        // the keyboard: its words must be those its program knows
        let all: [KeyboardSetting] = [.mode(0), .mode(1), .mode(2), .layout(0), .layout(1), .automatic(true), .automatic(false), .stayAway(true), .stayAway(false), .handle(true), .handle(false), .words(true), .words(false), .clicks(true), .clicks(false)]
        if let source = ProcessInfo.processInfo.environment["KEYBOARD_SOURCE"].flatMap({ try? String(contentsOfFile: $0, encoding: .utf8) }) {
            for word in all.map(\.command) + ["show", "hide"] { check(source.contains("case \"\(word)\":"), "the keyboard does not know \(word)") }
            for key in ["KbdFloatingMode", "KbdLandscapeLayoutStyle", "KbdAutoPopupEnabled", "KbdSilenceOnExternalKeyboard", "KbdShowEdgeCapsule", "KbdQuickTypeEnabled", "KbdKeySoundEnabled"] { check(source.contains("\"\(key)\""), key) }
            check(source.contains("case \"dump\": answerState()"), "this is not the keyboard as it is built")
            let own = (try? String(contentsOf: URL(filePath: ProcessInfo.processInfo.environment["KEYBOARD_SOURCE"]!).deletingLastPathComponent().appending(path: "own.txt"), encoding: .utf8)) ?? ""
            check(own.contains("\"TOUCH_KEYBOARD_LOG\"") && own.contains("log(\"started trusted=\\(isTrusted ? 1 : 0)\")"), "what install.sh reads in its log")
            check(source.contains("NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.assistiveTechHighWindow)))") && source.contains("panel.level = baseLevel\n"), "the level of its window")
            check(own.components(separatedBy: "statusItem(withLength").count == 2 && !own.contains("autosaveName") && !own.contains("item.isVisible") && !own.contains("item?.isVisible"), "it has one icon and leaves alone whether that is seen")
            // everything its menu had is in the panel; a new entry there must be looked at here
            let menu = Set(own.matches(of: #/\badd\("([^"]+)"/#).map { String($0.1) })
            check(menu == ["Allow it to type…", "Show when a text field is tapped", "Stay away while a keyboard is connected", "Handle at the edge of the screen", "Word suggestions", "Key clicks", "Quit"], "the keyboard's menu is another one: \(menu)")
            check(source.contains("NSRect(x: 0, y: 0, width: 48, height: 48)") && source.contains("NSWindow.Level(rawValue: Self.keyboardBaseLevel.rawValue + 1)") && source.contains("vf.maxX - cp.frame.width - 6"), "its handle")
            print("keyboard's words, settings, log, level, menu, icon and handle: checked against it as it is built")
        }
        check(KeyboardTalk.settings { _ in nil } == Reading.Keyboard(), "usual settings")
        check(KeyboardTalk.settings { ["KbdFloatingMode": 1, "KbdKeySoundEnabled": false][$0] } == Reading.Keyboard(mode: 1, clicks: false), "own settings")
func seen(_ pid: Int, _ level: Int, _ alpha: Double) -> [String: Any] { [kCGWindowOwnerPID as String: NSNumber(value: pid), kCGWindowLayer as String: NSNumber(value: level), kCGWindowAlpha as String: NSNumber(value: alpha)] }
        let keys = seen(7, KeyboardTalk.level, 1), edge = seen(7, KeyboardTalk.level + 1, 0.72), others = seen(8, KeyboardTalk.level, 1)
        check(KeyboardTalk.isShown([edge, others, keys], [7]) && !KeyboardTalk.isShown([edge, others, seen(7, KeyboardTalk.level, 0.02), seen(7, 25, 1), [:]], [7]) && !KeyboardTalk.isShown([keys], []), "the keyboard's window")

        // ray tracing's list
        check(RayList.changed(["a.B"], "A.b", false) == [] && RayList.changed(["x"], "y", true) == ["x", "y"] && RayList.changed(["X"], "x", true) == ["x"], "list")
        let rays = RayList.reading(["gone.app", "org.B"], [("org.a", "Alpha"), ("org.b", "Beta")])
        check(rays.apps.map(\.id) == ["org.b", "gone.app", "org.a"] && rays.apps.map(\.on) == [true, true, false], "chosen first, also when no longer installed")
        check(!RayList.supported("/no/such/driver") && !RayList.supported("/bin/ls"), "driver without the list")

        // plugins
        let folder = URL(filePath: CommandLine.arguments[1]), every = AddOn.all(in: folder.deletingLastPathComponent()) { $1 == "speed" ? 1.3 : $1 == "tap" ? false : $1 == "scroll" ? 99 : nil }, one = every.filter { $0.id == folder.lastPathComponent }
        check(every.count == AddOn.folders(in: folder.deletingLastPathComponent()).count, "every plugin beside it is understood too"); check(one.count == 1 && one[0].id == "touchpad" && one[0].job == "local.touchpad-helper" && one[0].domain == "local.touchpad-helper", "the touchpad's tile")
        check(one[0].settings.map(\.key) == ["speed", "scroll", "tap", "swipes"] && one[0].settings.map(\.value) == [.number(1.3), .number(5), .yes(false), .yes(true)], "its settings"); check(one[0].permissions.map(\.name) == ["Input Monitoring", "Accessibility"], "its permissions")
        check(AddOn.all(in: URL(filePath: "/no/such/folder")) { _, _ in nil }.isEmpty, "no plugins, nothing")
        let good: [String: Any] = ["Title": "T", "Symbol": "s", "Line": "l", "Domain": "d.e"]
        check(AddOn(id: "x", tile: good, agent: ["Label": "a.b"]) { _, _ in nil } != nil, "a small plugin")
        for (key, value) in [("Title", String(repeating: "x", count: 30)), ("Domain", "com.apple.finder"), ("Domain", "NSGlobalDomain"), ("Domain", "../x"), ("Line", ""), ("Permissions", ["Magic"])] as [(String, Any)] {
            var bad = good; bad[key] = value; check(AddOn(id: "x", tile: bad, agent: ["Label": "a.b"]) { _, _ in nil } == nil, "\(key) \(value)") }
        check(AddOn(id: "x", tile: good, agent: ["Label": "com.apple.Dock"]) { _, _ in nil } == nil && AddOn(id: "x", tile: good, agent: [:]) { _, _ in nil } == nil, "a job that is none of ours")

        // the PIN's rules, as in PIN Lock
        check(pinProblem("482913", "482913") == nil && pinProblem("482", "482") != nil && pinProblem("111111", "111111") != nil && pinProblem("123456", "123456") != nil && pinProblem("482913", "482914") != nil, "PIN")
        check(said(["ok": true]) == nil && said(nil) != nil && said(["ok": false, "error": "invalid_macos_password"]) == "That is not your Mac password.", "answers")

        // its icon: hidden as AppKit reads it, the newer key first
        func icon(_ cc: Bool?, _ old: Bool?) -> Bool { KeyboardTalk.iconHidden { $0.contains("VisibleCC") ? cc : old } }
        check(!icon(nil, nil) && icon(false, nil) && icon(nil, false) && icon(false, true) && !icon(true, false) && !icon(true, nil), "the keyboard's icon")
        // the two handles never one over the other (a screen of 800 by 1280 to the right of nothing; the window server counts from above)
        func box(_ r: NSRect, _ level: Int = KeyboardTalk.level + 1, _ pid: Int = 7) -> [String: Any] { seen(pid, level, 0.72).merging([kCGWindowBounds as String: r.dictionaryRepresentation]) { $1 } }
        let room = NSRect(x: 0, y: 0, width: 800, height: 1280), its = box(NSRect(x: 746, y: 1136, width: 48, height: 48))
        func find(_ w: [String: Any]) -> NSRect? { KeyboardTalk.handle([keys, w], [7], room: room, top: 1280) }
        check(find(its) == NSRect(x: 746, y: 96, width: 48, height: 48), "its handle: \(String(describing: find(its)))")
        check(find(box(NSRect(x: 6, y: 1136, width: 48, height: 48))) == nil && find(box(NSRect(x: 746, y: 1136, width: 48, height: 48), KeyboardTalk.level)) == nil && find(box(NSRect(x: 746, y: 1136, width: 48, height: 48), KeyboardTalk.level + 1, 8)) == nil
              && find(box(NSRect(x: 600, y: 900, width: 200, height: 300))) == nil, "at the left edge, or not a handle")
        for high in [1280, 800] as [CGFloat] {
            let all = 40.0...(high - 40)
            check(beside(high * 0.72 - 56, 112, 96...144, all) == high * 0.72 - 56 && beside(5000, 112, nil, all) == high - 152 && beside(-5, 112, nil, all) == 40, "free")
            for low in stride(from: 4 as CGFloat, through: high - 52, by: 7) { for wanted in stride(from: 0 as CGFloat, through: high, by: 13) {
                let y = beside(wanted, 112, low...(low + 48), all)
                check(y >= 40 && y + 112 <= high - 40 && (y >= low + 60 || y + 112 <= low - 12), "over the keyboard's handle: \(low), \(wanted), \(y)")
            } }
        }

        // the handle at the edge: there when the menu bar is not
        func handle(_ mode: HandleMode, _ options: NSApplication.PresentationOptions = [], bar: Bool = false, full: Bool = false, upright: Bool = false) -> HandleLook? { handleWanted(mode, options, barHides: bar, barInFullScreen: full, upright: upright) }
        check(handle(.automatic) == nil && handle(.automatic, .fullScreen) == .bar && handle(.automatic, .fullScreen, full: true) == nil && handle(.automatic, .autoHideMenuBar) == .bar && handle(.automatic, bar: true) == .bar, "handle by itself")
        check(handle(.automatic, upright: true) == .button && handle(.automatic, .fullScreen, upright: true) == .bar && handle(.automatic, .fullScreen, full: true, upright: true) == .button && handle(.automatic, bar: true, upright: true) == .bar, "upright the button stands for the icon")
        check(handle(.always) == .bar && handle(.always, upright: true) == .button && handle(.never, .fullScreen, bar: true, upright: true) == nil, "handle always, never")
        MainActor.assumeIsolated { for look in [HandleLook.bar, .button] { let size = Handle.size(look).height, at = beside(1280 * 0.72 - size / 2, size, 96...144, 40...1240); check(at == 1280 * 0.72 - size / 2 && Handle(look, glass: false).frame.size == Handle.size(look), "its usual place is free, upright") } }
        for wanted in 0...1280 {                                              // as seen on the tablet upright: the keyboard's round button at (770, 1110) from the top
            let y = beside(CGFloat(wanted), 52, 146...194, 40...1240)
            check(y >= 40 && y + 52 <= 1240 && (y >= 206 || y + 52 <= 134) && beside(1280 * 0.72 - 26, 52, 146...194, 40...1240) == 1280 * 0.72 - 26, "the button over the keyboard's: \(wanted), \(y)")
        }

        // how it comes
        func comes(_ setting: String?, _ glass: Bool, _ still: Bool = false) -> Opening { .wanted(setting, glass: glass, reduceMotion: still) }
        check(comes(nil, true) == .still && comes(nil, false) == .fade && comes("slide", true) == .slide && comes("nonsense", true) == .still && comes("fade", false, true) == .still && Opening.still.takes == 0, "opening")

        // the pages stay; only the one that is seen gets new readings, another one when it is turned to
        MainActor.assumeIsolated {
            let model = Model(); var one = Reading.busy(); model.take(one)
            check(pages(one) == [.keyboard, .charge, .pin, .rays, .plugins, .more] && pages(Reading()) == [.plugins, .more] && pages(.example()).contains(.addon("Lamp")), "pages")
            for glass in [false, true] {
                let model = Model(); one = .busy(); model.glass = glass; model.take(one)
                let deck = Deck(model); deck.frame.size = panelPlace(CGRect(x: 0,y: 0,width: 1280,height: 776)).size
                func seen(_ page: Model.Page) -> Bool { deck.made.allSatisfy { ($1.sheet ?? $1.host).isHidden == ($0 != page) } && deck.page == page }
                check(deck.made.count == 1 && seen(.tiles) && deck.made[.tiles]!.host.frame == CGRect(x: 488, y: 12, width: 420, height: 752), "one page at first, at the right")
                if glass { deck.layoutSubtreeIfNeeded(); check(deck.places.isEmpty, "one standard material; no per-tile glass transitions") }
                model.page = .keyboard; let keyboard = deck.made[.keyboard]!, tiles = deck.made[.tiles]!
                check(seen(.keyboard) && (keyboard.sheet != nil) == glass && tiles.sheet == nil, "one page is seen, on one sheet of glass")
                if let sheet = keyboard.sheet { check(sheet.frame.minX == 488 && sheet.frame.minY == 12 && sheet.frame.width == 420 && sheet.frame.height > 300 && sheet.frame.height <= 752 && sheet.cornerRadius == Look.sheet, "the glass is as large as the page: \(sheet.frame)") }
                var drawn = 0; let a = tiles.face.objectWillChange.sink { drawn += 1 }
                one.keyboard!.clicks = false; model.take(one); check(keyboard.face.now.keyboard?.clicks == false && drawn == 0 && tiles.face.now.keyboard?.clicks == true, "a page behind gets nothing")
                model.wish(.keyboardSet(.words(false))); check(keyboard.face.now.keyboard?.words == false, "a finger is answered on the page")
                model.page = .tiles; check(tiles.face.now == model.now && drawn == 1 && deck.made[.tiles]!.host === tiles.host && seen(.tiles), "back on the same page, with the new reading")
                model.page = .plugins; model.page = .addon("Lamp"); check(deck.from == .plugins && seen(.addon("Lamp")), "a page behind a page is still the glass of the tile")
                model.page = .tiles; model.page = .keyboard; check(deck.from == .keyboard && seen(.keyboard), "from the next tile")
                deck.frame.size = NSSize(width: 500, height: 400); check((keyboard.sheet ?? keyboard.host).frame.minX == 68 && (keyboard.sheet ?? keyboard.host).frame.width == 420 && deck.made[.tiles]!.host.frame.height == 376, "a small screen")
                _ = a
            }
            check(panelPlace(CGRect(x: 0,y: 0,width: 800,height: 1256)).width == 440 && panelPlace(CGRect(x: 0,y: 0,width: 1280,height: 776)).width == 920 && panelPlace(CGRect(x: 30,y: 20,width: 500,height: 400)) == CGRect(x: 30,y: 20,width: 500,height: 400), "notification lane and narrow fallback")
            let small = Sheet(); small.setFrameSize(NSSize(width: 48, height: 48)); check(small.cornerRadius == 24, "small glass is round")
        }

        // a test window under the wallpaper never takes the focus from whoever works at this computer
        MainActor.assumeIsolated {
            let low = Quiet.panel(Model(), .zero, level: Preview.under), usual = Quiet.panel(Model(), .zero)
            check(!low.canBecomeKey && usual.canBecomeKey && !Quiet(.statusBar).canBecomeKey, "who may take the focus")
        }

        // a new reading at the top does not touch the tiles, and the same words are not drawn again
        MainActor.assumeIsolated {
            let model = Model(); var tiles = 0, top = 0, one = Reading.example()
            model.take(one)
            let a = model.objectWillChange.sink { tiles += 1 }, b = model.status.objectWillChange.sink { top += 1 }
            one.power!.watts = 6.2; model.take(one); check(tiles == 0 && top == 1 && model.status.now.watts == 6.2, "only the top")
            one.power!.watts = 6.21; one.degrees = 31.2; model.take(one); check(tiles == 0 && top == 1, "the same words")
            one.rotation!.locked = true; model.take(one); check(tiles == 1 && top == 1 && model.now.rotation!.locked, "only the tiles")
            _ = (a, b)
        }

        // the driver's record of pictures
        var raw = [UInt8](repeating: 0, count: 64 + 128 * 40)
        func put(_ at: Int, _ v: UInt64, _ n: Int) { for i in 0..<n { raw[at + i] = UInt8(truncatingIfNeeded: v >> (8 * UInt64(i))) } }
        put(0, 1, 4); put(4, 5, 4); for i in 0..<5 { for (k, v) in [1000, 3000, 9000].enumerated() { put(64 + i * 40 + k * 8, UInt64(1_000_000 + i * 8333 + v), 8) } }
        let read = pictures(raw)!
        check(read.count == 5 && read.ring[4] == Picture(arrived: 1_034_332, flipped: 1_036_332, seen: 1_042_332), "record")
        raw[0] = 2; check(pictures(raw) == nil && pictures([1, 2]) == nil, "another kind of record")
        var five = Array(read.ring[0..<5]); let smooth = Judged(five, from: 1_000_000, to: 2_000_000)
        check(smooth.pictures == 5 && smooth.late == 0 && smooth.first == 9 && abs(smooth.longest - 8.333) < 0.001 && smooth.wait == 2, "smooth")
        five[4].seen += 8333; five.append(Picture(arrived: 1_500_000, flipped: 1_501_000, seen: 1_502_000)); let odd = Judged(five, from: 1_000_000, to: 2_000_000)
        check(odd.late == 1 && odd.pictures == 6 && abs(odd.longest - 16.666) < 0.001, "one late, and a pause is not late")
        let table = MainActor.assumeIsolated { Compare.report([.init(look: "glass", what: "opening", from: 1_000_000, to: 2_000_000, own: 12.3, all: 5), .init(look: "solid", what: "opening", from: 3_000_000, to: 4_000_000, own: 4, all: nil), .init(look: "glass", what: "first opening", from: 1_000_000, to: 2_000_000, own: 30, all: 5)], (five, 0)) }
        check(table.contains { $0.hasPrefix("opening") && $0.contains("glass") && $0.contains("12.3") && $0.contains("1 (16.7 %)") && $0.contains("9.0") } && table.contains { $0.contains("solid") && $0.contains(" 0 ") } && table.count == 7, "the table: " + table.joined(separator: "\n"))
        check(Judged(five, from: 3_000_000, to: 4_000_000).first == nil && Recorder({nil}) == nil, "no picture; no exposed record fixture")
        if let live = Recorder.read() {
            check(live.ring.count == 128,"actual tablet frame record shape")
            guard let recorder = Recorder() else { fatalError("frame recorder not available on actual tablet") }
            let stopped = recorder.stop()
            check(stopped.lost >= 0,"actual tablet recorder stops")
        } else {check(Recorder() == nil,"no record on a conventional Mac")}

        // clocks and counts that go back or round, empty steps, nonsense in the record: no number may end the program
        check(span(5, 9) == 4 && span(9, 5) == -4 && span(.max, 1) == 2, "span")
        let tablet = Work(ms: 3006.998, woken: 7), later = Work(ms: 3000.720, woken: 5)          // as it was in the crash of 2026-12-31
        check(later.since(tablet) == nil && later.words(since: tablet, seconds: 2) == "at rest, not on the screen: work unknown, the system's count went back by 6.28 ms and 0 wake-ups in 2.0 s", later.words(since: tablet, seconds: 2))
        check(tablet.since(later).map { abs($0 - 6.278) < 0.001 } == true && Work.now().ms > 0, "work")
        /// The driver's record after so many pictures, one each 8.333 ms from 1 s on.
        func record(_ n: Int, first: UInt32 = 0) -> (count: UInt32, ring: [Picture]) {
            var ring = [Picture](repeating: Picture(arrived: 0, flipped: 0, seen: 0), count: 128)
            for i in max(0, n - 128)..<max(n, 0) { let t = UInt64(1_000_000 + i * 8333); ring[Int((first &+ UInt32(i)) & 127)] = Picture(arrived: t, flipped: t + 2000, seen: t + 8000) }
            return (first &+ UInt32(n), ring)
        }
        for first in [UInt32(0), 100, .max - 60, .max] {                    // the ring goes round in each, the count too in the last two
            var c = Collected(); for n in stride(from: 2, through: 302, by: 25) { c.take(record(n, first: first)) }
            check(c.all.count == 300 && c.lost == 0 && zip(c.all, c.all.dropFirst()).allSatisfy { $1.arrived - $0.arrived == 8333 }, "collected from \(first): \(c.all.count)")
            check(Judged(c.all, from: 1_000_000, to: 9_000_000).late == 0, "smooth from \(first)")
        }
        var c = Collected(); c.take(record(0)); c.take(record(0)); check(c.all.isEmpty, "nothing drawn yet"); c.take(record(1)); c.take(record(10)); check(c.all.filter { $0.arrived > 0 }.count == 8, "from the start")
        c = Collected(); c.take(record(2)); c.take(record(402)); check(c.all.count == 120 && c.lost == 280, "missed"); c.take(record(5)); c.take(record(9)); check(c.all.count == 124, "the driver counts anew"); c.take((7, [])); check(c.all.count == 124, "no ring")
        var dice = SystemRandomNumberGenerator()
        MainActor.assumeIsolated {
            func step(_ what: String, _ look: String, _ from: UInt64, _ to: UInt64, _ all: Double?) -> Compare.Step { .init(look: look, what: what, from: from, to: to, own: span(from, to), all: all) }
            let empty = Compare.report([step("opening", "glass", 5, 9, nil), step("moving behind it", "none", 9, 5, nil), step("first opening", "solid", 0, .max, 1)], ([], 3))
            check(empty.count == 6 && empty.contains { $0.contains("MISSED 3") } && !empty.contains { $0.contains("nan") || $0.contains("inf") }, empty.joined(separator: "\n"))
            check(Compare.report([], ([], 0)).count == 3 && Compare.report([], nil).count == 2, "no steps")
            for _ in 0..<1500 {
                func any() -> UInt64 { switch dice.next() % 4 { case 0: 0; case 1: .max - dice.next() % 3; case 2: dice.next() % 100_000; default: dice.next() } }
                var c = Collected(), steps: [Compare.Step] = []
                for _ in 0..<4 { c.take((UInt32(truncatingIfNeeded: any()), (0..<128).map { _ in Picture(arrived: any(), flipped: any(), seen: any()) })) }
                for what in ["opening", "first opening"] { steps.append(step(what, "glass", any(), any(), dice.next() % 2 == 0 ? nil : 1)) }
                check(!Compare.report(steps, (c.all, c.lost)).isEmpty, "nonsense")
            }
        }
        var again = 0; let driver = Recorder { again += 1; return record(2 + again * 30) }!; Thread.sleep(forTimeInterval: 0.5); let got = driver.stop(); check(got.all.count >= 60 && got.lost == 0, "a recorder on a made-up driver: \(got.all.count)")
        check(Kernel.write("kern.maxfiles", 1 << 40) == EINVAL && Kernel.write("kern.maxfiles", .min) == EINVAL, "a kept setting too large for the kernel")

        // Turn Screen's settings come along once; own ones stay
        let name = "local.tablet-controls.test-\(getpid())", store = UserDefaults(suiteName: name)!
        takeOver(from: { ["Locked": true, "Way": 270, "ChargeLimit": 80, "MenuBar": true][$0] }, to: store)
        takeOver(from: { ["Locked": false, "Way": 0, "ChargePassthrough": true][$0] }, to: store)
        check(store.bool(forKey: "Locked") && store.integer(forKey: "Way") == 270 && store.integer(forKey: "ChargeLimit") == 80 && store.bool(forKey: "ChargePassthrough") && store.object(forKey: "MenuBar") == nil, "take over")
        if Kernel.number(Keeper.limit) == nil {                             // on a Mac without the switch: nothing kept, the reason said
            check(!Keeper(store: store).set(Keeper.limit, 90).isEmpty && store.integer(forKey: "ChargeLimit") == 80, "a refused limit is not kept") }

        // the kept choices at login, with a made-up kernel
        var kernel: [String: Int] = [:], answer: Int32 = 0, asked = 0
        func made() -> Keeper { Keeper(store: store) { asked += 1; if answer == 0 { kernel[$0] = $1 }; return answer } }
        made().start(); check(kernel == [Keeper.limit: 80, Keeper.way: 1], "nobody chose about the cover: it is not written")
        kernel = [:]; check(made().set(Keeper.cover, Keeper.coverOn) == "" && kernel == [Keeper.cover: 3] && store.object(forKey: "Cover") as? Bool == true, "cover on")
        kernel = [:]; made().start(); check(kernel == [Keeper.limit: 80, Keeper.way: 1, Keeper.cover: 3], "written again at login")
        kernel = [:]; made().start(charge: false); check(kernel == [Keeper.cover: 3], "with the old Turn Screen only the cover")
        answer = EPERM; kernel = [:]; asked = 0; let late = made(); late.start(); check(late.owed.count == 3 && kernel.isEmpty, "refused at first"); answer = 0; late.pay(); check(late.owed.isEmpty && kernel[Keeper.cover] == 3 && asked == 6, "written later")
        answer = EPERM; check(!late.set(Keeper.cover, 0).isEmpty && store.object(forKey: "Cover") as? Bool == true, "a refused choice is not kept"); answer = 0
        check(late.coverHeld(3) == "" && store.bool(forKey: "Cover") && !late.coverHeld(1).isEmpty && !store.bool(forKey: "Cover") && late.coverHeld(0) == "", "the driver took it back")
        kernel = [:]; check(late.set(Keeper.cover, 0) == "" && kernel == [Keeper.cover: 0] && store.object(forKey: "Cover") as? Bool == false, "cover off")

        // may this person set a switch? asking changes nothing (switches of every Mac: one of root's, one that is only this program's)
        let own = "vm.self_region_page_size", roots = "kern.maxfiles", then = (Kernel.number(own), Kernel.number(roots))
        check(then.0 != nil && Kernel.mayWrite(own) && (getuid() == 0 || !Kernel.mayWrite(roots)) && !Kernel.mayWrite("kern.no_such_switch") && then == (Kernel.number(own), Kernel.number(roots)), "may write")

        // the keyboard afterwards as before
        var keep = KeyboardKeep(); check(keep.word(true) == nil && keep.word(false) == nil, "never heard of, left alone")
        keep.heard(true); keep.heard(false); check(keep.word(true) == nil && keep.word(false) == "show", "it was there")
        keep.shown = false; keep.heard(true); check(keep.word(true) == "hide" && keep.word(false) == nil, "sent away in the panel")
        if let source = ProcessInfo.processInfo.environment["KEYBOARD_SOURCE"].flatMap({ try? String(contentsOfFile: $0, encoding: .utf8) }) {
            let over = source.matches(of: #/(?:assistiveTechHighWindow\)\)|[lL]evel\.rawValue) \+ (\d+)/#).compactMap { Int($0.1) }
            check(over.count >= 4 && Quiet.overKeyboard.rawValue > Int(CGWindowLevelForKey(.assistiveTechHighWindow)) + over.max()!, "the panel is above all of the keyboard's windows")
        }
        store.removePersistentDomain(forName: name)

        // parts: started once, never twice, stopped
        let fake = URL(filePath: NSTemporaryDirectory()).appending(path: "tablet-controls-logic-\(getpid())")
        try! FileManager.default.createDirectory(at: fake, withIntermediateDirectories: true)
        setenv("FAKE", fake.path, 1); Launchd.tool = CommandLine.arguments[2]
        let job = fake.appending(path: "job.plist")
        try! PropertyListSerialization.data(fromPropertyList: ["Label": "x.job", "ProgramArguments": ["/bin/ls"]], format: .xml, options: 0).write(to: job)
        check(!Launchd.known("x.job") && Launchd.start("x.job", job) == nil && Launchd.running("x.job") && Launchd.start("x.job", job) == nil, "start")
        FileManager.default.createFile(atPath: fake.appending(path: "notrunning").path, contents: nil)
        check(Launchd.start("x.job", job) == nil && FileManager.default.fileExists(atPath: fake.appending(path: "kicked").path), "a job that quit is started again")
        check(Launchd.restart("x.job", job) == nil && (try! String(contentsOf: fake.appending(path: "orders"), encoding: .utf8)).contains("kickstart -k gui/\(getuid())/x.job"), "restart")
        Launchd.stop("x.job"); check(!Launchd.known("x.job"), "stop"); Launchd.stop("x.job")
        check(Launchd.start("x.none", fake.appending(path: "none.plist")) != nil, "a job that is not there")
        let orders = try! String(contentsOf: fake.appending(path: "orders"), encoding: .utf8)
        check(!orders.contains("TWICE") && orders.components(separatedBy: "bootout").count == 2, "orders")
        check(Launchd.pid("job = {\n\tstate = running\n\tpid = 77\n") == 77 && Launchd.pid("job = {\n\tstate = waiting\n") == nil, "pid")
        check(Launchd.trouble("x.job", job).contains("does not run"), "a job that is not there is trouble")
        let me = fake.appending(path: "me.plist"), myself = Bundle.main.executableURL!.path; setenv("FAKE_PID", "\(getpid())", 1); try! FileManager.default.removeItem(at: fake.appending(path: "notrunning"))
        for (path, right) in [(myself, true), ("/bin/ls", false)] {
            try! PropertyListSerialization.data(fromPropertyList: ["Label": "x.me", "ProgramArguments": [path]], format: .xml, options: 0).write(to: me)
            _ = Launchd.start("x.me", me); check(Launchd.trouble("x.me", me).isEmpty == right, "runs from its place: " + Launchd.trouble("x.me", me)); Launchd.stop("x.me")
        }
        // plugins: how they are, and taking one away
        check(AddOn.given("Input Monitoring", in: "12:00 started; Input Monitoring no, Accessibility yes\n12:01 started; Input Monitoring yes, Accessibility yes\n") == true && AddOn.given("Accessibility", in: "started; Input Monitoring yes, Accessibility no") == false
              && AddOn.given("Accessibility", in: "started; Accessibility yes\nstarted; Accessibility no") == false && AddOn.given("Camera", in: "started; Accessibility yes") == nil, "what a program says about its permissions")
        setenv("FAKE_PID", "99999998", 1)
        let shelf = fake.appending(path: "Add-ons"), bin = fake.appending(path: "Removed"), files = FileManager.default
        func has(_ path: String) -> Bool { files.fileExists(atPath: fake.appending(path: path).path) }
        func make(_ id: String, _ app: String, identifier: String) -> AddOn {
            let program = fake.appending(path: app).appending(path: "Contents/MacOS/thing"), here = shelf.appending(path: id), log = fake.appending(path: id + ".log")
            for folder in [program.deletingLastPathComponent(), here] { try! files.createDirectory(at: folder, withIntermediateDirectories: true) }
            if !files.fileExists(atPath: program.path) { try! files.copyItem(at: URL(filePath: "/bin/ls"), to: program) }
            func write(_ what: [String: Any], _ to: URL) { try! PropertyListSerialization.data(fromPropertyList: what, format: .xml, options: 0).write(to: to) }
            write(["CFBundleIdentifier": identifier], program.deletingLastPathComponent().deletingLastPathComponent().appending(path: "Info.plist"))
            write(["Label": "x." + id, "ProgramArguments": [program.path], "StandardOutPath": log.path], here.appending(path: "agent.plist"))
            write(["Title": id, "Symbol": "bell", "Line": "Does a thing.", "Domain": "x." + id, "Permissions": ["Accessibility"]], here.appending(path: "tile.plist"))
            try! Data("started; Accessibility no\n".utf8).write(to: log)
            _ = Launchd.start("x." + id, here.appending(path: "agent.plist"))
            return AddOn.all(in: shelf) { _, _ in nil }.first { $0.id == id }!
        }
        let whole = make("whole", "Apps/Whole.app", identifier: "x.whole")
        check(whole.program?.hasSuffix("Apps/Whole.app/Contents/MacOS/thing") == true && whole.log?.hasSuffix("whole.log") == true && whole.permissions == [.init(name: "Accessibility", given: nil)], "a plugin's files")
        check(Parts.remove(whole, from: shelf, to: bin) == nil && !has("Add-ons/whole") && !has("Apps/Whole.app") && !Launchd.known("x.whole"), "removed, with its own app")
        let gone = (try! files.contentsOfDirectory(atPath: bin.path)); check(gone.count == 1 && has("Removed/\(gone[0])/whole/tile.plist") && has("Removed/\(gone[0])/Whole.app/Contents/MacOS/thing"), "kept in Removed")
        let foreign = make("foreign", "Apps/Someone.app", identifier: "com.example.someone")
        check(Parts.remove(foreign, from: shelf, to: bin) == nil && !has("Add-ons/foreign") && has("Apps/Someone.app"), "an app that is not the plugin's own stays")
        let within = make("within", "Add-ons/within/In.app", identifier: "x.within")
        check(Parts.remove(within, from: shelf, to: bin) == nil && !has("Add-ons/within") && (try! files.contentsOfDirectory(atPath: bin.path)).contains { has("Removed/\($0)/within/In.app") }, "an app in the plugin's folder goes with it")
        let stays = make("stays", "Apps/Stays.app", identifier: "x.stays"), wall = fake.appending(path: "wall"); try! Data().write(to: wall)
        check(Parts.remove(stays, from: shelf, to: wall) != nil && has("Add-ons/stays/tile.plist") && has("Apps/Stays.app") && Launchd.known("x.stays"), "one that cannot be moved goes on running")
        try! files.setAttributes([.posixPermissions: 0o500], ofItemAtPath: shelf.path)
        check(Parts.remove(stays, from: shelf, to: bin) != nil && has("Add-ons/stays/tile.plist") && has("Apps/Stays.app") && Launchd.known("x.stays"), "its app is put back when its folder cannot be moved")
        try! files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: shelf.path); Launchd.stop("x.stays")
        let marks = UserDefaults(suiteName: name)!; Parts.mark("AddOnTiles", "b", true, marks); Parts.mark("AddOnTiles", "a", true, marks); Parts.mark("AddOnTiles", "b", false, marks)
        check(Parts.tiles(marks) == ["a"] && Parts.off(marks).isEmpty, "what the person chose"); marks.removePersistentDomain(forName: name)
        var some = Reading.example(); check(tiles(some).filter { if case .addon = $0 { true } else { false } }.isEmpty && tiles(some).last == .plugins && !tiles(Reading()).contains(.plugins), "only built-in tiles, and the page of the plugins")
        some.expect(.addonTile("Lamp", true)); check(tiles(some).last == .addon("Lamp") && pluginsLine(some.addons) == "1 of 2 on", "a tile when it is wanted")
        some.addons[1].running = false; check(pluginsLine(some.addons) == "Reading lamp does not run" && some.addons[1].state == "Does not run", "its program is gone"); some.addons[1].running = true
        some.addons[1].permissions[0].given = false; check(pluginsLine(some.addons) == "Reading lamp needs a permission", "a permission is missing"); some.expect(.addon("Lamp", on: false)); check(pluginsLine(some.addons) == "All off" && some.addons[1].state == "Off", "all off")
        some.expect(.addonRemove("Lamp")); some.expect(.addonRemove("Chimes")); check(some.addons.isEmpty && !tiles(some).contains(.plugins) && pages(some).contains(.plugins), "removed")

        for name in ["puzzlepiece.extension", "trash", "checkmark.circle.fill", "exclamationmark.triangle.fill", "questionmark.circle", "circle", "lamp.desk", "bell", "slider.horizontal.3", "lock.rotation", "lock.rotation.open", "rotate.left", "rotate.right", "keyboard", "hand.tap", "powerplug", "powerplug.fill", "speedometer", "lock.fill", "rays", "key.fill", "power", "arrow.clockwise", "hand.raised", "ellipsis", "xmark",
                     "chevron.left", "chevron.right", "plus", "minus", one[0].symbol] { check(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "symbol \(name)") }
        print("tablet controls: ok")
    }
}
