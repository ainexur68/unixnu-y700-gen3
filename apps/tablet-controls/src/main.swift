// SPDX-License-Identifier: BSD-2-Clause-Patent
// Tablet Controls: one icon in the menu bar and one panel for the tablet's own switches. See README.md.
//   tablet-controls            shows the panel (of the copy that runs already, if there is one)
//   tablet-controls --login    the launch agent: starts the parts, then waits in the menu bar
//   tablet-controls --look     prints what it finds, changes nothing
//   tablet-controls --check    does each part run, from its place? for install.sh
//   tablet-controls --take-over  copies Turn Screen's settings, once; for install.sh
//   tablet-controls --pin      the window for the PIN
//   tablet-controls --preview  shows it with made-up readings, switches nothing; --compare measures glass against solid. See Preview.swift
import AppKit
import SwiftUI

let openPanel = Notification.Name("local.tablet-controls.open"), lookAgain = Notification.Name("local.tablet-controls.parts")

final class Hub: NSObject, NSApplicationDelegate {
    private let store = UserDefaults.standard, model = Model(), slowly = DispatchQueue(label: "local.tablet-controls.slow", qos: .userInitiated)
    private lazy var turning = Turning(store: store)
    private lazy var keeper = Keeper(store: store)
    private var item: NSStatusItem!, window: Quiet?, handle: Quiet?, clock: Timer?, watching: [NSKeyValueObservation] = []
    private var kept: Quiet?, warming: Task<Void, Never>?, warmed = false, handleGlass = false, handleLook = HandleLook.bar      // window: while it is on the screen; kept: the same one, also between
    private let measurements = VisibleMetrics()
    private lazy var acControl = ACSleepControl(store: store)
    private var acStatus: ACSleepStatus?, acBusy = false
    private var acReadGeneration = -1
    private var lastMetrics=Metrics(), lastPower:Power?, lastDegrees:Double?
    private var generation = 0, visibility = TurnVisibility()
    private var sessionVisible: Bool { visibility.visible }
    private var slow = Slow(), asked = 0, chargeTrouble = "", noteUntil = Date.distantPast, locking = false, looking = false
    private var others: NSRect?, dragging = false, geometryWork: DispatchWorkItem?      // the keyboard's handle: where it was last
    private var coverMine = false, keep = KeyboardKeep(), putBack: DispatchWorkItem?
    private var raysSupported: Bool?, apps: [(id: String, name: String)] = []

    /// What takes longer than a moment to find out; asked for in the background, only while the panel is open.
    private struct Slow { var keyboardRunning = false, pin: Reading.Pin?, addons: [AddOn] = [], rays: Reading.Rays? }

    static func oldTurner() -> Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: "local.turnscreen").isEmpty }

    func applicationDidFinishLaunching(_: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "controls"
        item.isVisible = true                                           // the only one there is
        item.button?.image = NSImage(systemSymbolName: Handle.symbol, accessibilityDescription: "Tablet Controls")
        item.button?.toolTip = "Tablet Controls"
        item.button?.target = self
        item.button?.action = #selector(tapped)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        turning.allowed = { !Self.oldTurner() }
        keeper.start(charge: !Self.oldTurner())
        model.ask = { [weak self] in self?.fulfil($0) }

        let far = DistributedNotificationCenter.default()
        far.addObserver(self, selector: #selector(show), name: openPanel, object: nil, suspensionBehavior: .deliverImmediately)
        far.addObserver(self, selector: #selector(partsChanged), name: lookAgain, object: nil, suspensionBehavior: .deliverImmediately)
        far.addObserver(self, selector: #selector(keyboardGeometry), name: .init("org.unixnu.opdkbd.Command"), object: nil, suspensionBehavior: .coalesce)
        far.addObserver(self, selector: #selector(keyboardGeometry), name: .init("org.unixnu.opdkbd.Geometry"), object: nil, suspensionBehavior: .coalesce)
        far.addObserver(self, selector: #selector(screenLocked), name: .init("com.apple.screenIsLocked"), object: nil, suspensionBehavior: .deliverImmediately)
        far.addObserver(self, selector: #selector(screenUnlocked), name: .init("com.apple.screenIsUnlocked"), object: nil, suspensionBehavior: .deliverImmediately)
        let workspace=NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(sessionAway), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        workspace.addObserver(self, selector: #selector(sessionBack), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        workspace.addObserver(self, selector: #selector(screenAway), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(screenBack), name: NSWorkspace.screensDidWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(lookChanged), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        watching = [NSApp.observe(\.currentSystemPresentationOptions) { [weak self] _, _ in DispatchQueue.main.async { self?.placeHandle() } },
                    NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in DispatchQueue.main.async { self?.warmLater(2) } }]
        visibility.unlocked = onScreen()
        visibility.awake = CGDisplayIsAsleep(CGMainDisplayID()) == 0
        turning.setVisible(sessionVisible)
        placeHandle()
        if CommandLine.arguments.contains("--login") { warmLater(4) } else { show() }
    }
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool { show(); return false }

    // MARK: the window

    @objc private func tapped() { if window == nil { show() } else { close(keyboard: true) } }
    private var screen: NSScreen? { builtInScreen() }
    @objc private func show() {
        guard window == nil, sessionVisible, let screen else { return }
        generation += 1; measurements.reset(); lastMetrics=Metrics(); lastPower=nil; lastDegrees=nil
        model.status.now=Top(Reading())
        asked = 0
        putBack?.cancel()
        keep = KeyboardKeep()
        warming?.cancel()
        let new = panel(screen), way = Opening.wanted(store.string(forKey: "Opening"), glass: model.glass, reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        model.page = .tiles
        model.moves = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        new.appear(way)
        window = new
        CATransaction.flush()
        keep.heard(KeyboardTalk.shown())                                // now, before it answers to the tap
        DispatchQueue.main.asyncAfter(deadline: .now() + way.takes) { [weak self] in if self?.window === new, self?.clock == nil { self?.opened() } }
    }
    /// The panel's window, with the readings it had last; built when there is none yet, or when the look was changed.
    private func panel(_ screen: NSScreen) -> Quiet {
        let glass = glassNow(store), place = Quiet.place(on: screen)
        if let kept, model.glass == glass {
            if kept.frame != place { kept.setFrame(place, display: true) }
            return kept
        }
        model.glass = glass
        // Visual prewarm without telemetry or IPC.
        let new = Quiet.panel(model, place, focus: store.object(forKey: "Focus") as? Bool ?? true)      // without it the glass is flat and grey; a way back, should the focus trouble anything
        kept = new
        return new
    }
    /// Everything that is not needed for the first picture: it comes after the opening, so that nothing holds that up.
    private func opened() {
        guard window != nil, sessionVisible else { return }
        coverMine = Kernel.mayWrite(Keeper.cover)
        model.take(quick())
        lookSlowly()
        placeHandle()
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in self?.tick() }
        timer.tolerance = 0.75
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.window?.keepTaps() }
    }
    /// keyboard: put it back as it was. Not where something else follows that wants it, as the window for the PIN.
    private func close(keyboard: Bool = false) {
        generation += 1; measurements.reset(); lastMetrics=Metrics(); lastPower=nil; lastDegrees=nil
        if keyboard { putKeyboardBack() }
        clock?.invalidate()
        clock = nil
        window?.orderOut(nil)
        (window?.contentView as? Deck)?.finishTransition()
        window = nil
        model.moves = false
        placeHandle()
        DispatchQueue.main.async { [self] in if window == nil { model.page = .tiles; if !model.now.note.isEmpty { model.now.note = "" } } }      // for the next time; not from the page's own button
        if !warmed { warmLater(2) }
    }
    /// Builds the panel before it is wanted, and again when the screen or its colours are others (when it is open: once it is closed), so that also the first opening is quick. At rest the window is off the screen and nothing runs.
    private func warmLater(_ seconds: Double) {
        // Do not render or query a hidden window. panel() rebuilds lazily if the look changed.
        warming?.cancel(); warmed=true
    }
    private func putKeyboardBack() {
        guard window != nil, keep.shown != nil else { return }
        let keep = keep, work = DispatchWorkItem { [weak self] in
            if self?.window == nil, let word = keep.word(KeyboardTalk.shown()) { KeyboardTalk.say(word) }
        }
        putBack = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)       // it decides a moment after a tap
    }
    @objc private func keyboardGeometry() {
        geometryWork?.cancel()
        let work=DispatchWorkItem { [weak self] in if self?.sessionVisible == true { self?.placeHandle() } }
        geometryWork=work
        DispatchQueue.main.asyncAfter(deadline:.now()+0.25,execute:work)
    }
    private func visibilityChanged() {
        guard turning.setVisible(sessionVisible) else { return }
        if sessionVisible { placeHandle() }
        else { geometryWork?.cancel(); close() }
    }
    @objc private func sessionAway() { visibility.active=false; visibilityChanged() }
    @objc private func sessionBack() { visibility.active=true; visibility.unlocked=onScreen(); visibilityChanged() }
    @objc private func screenAway() { visibility.awake=false; visibilityChanged() }
    @objc private func screenBack() { visibility.awake=true; visibility.unlocked=onScreen(); visibilityChanged() }
    @objc private func screenLocked() { visibility.unlocked=false; visibilityChanged() }
    @objc private func screenUnlocked() { visibility.unlocked=true; visibilityChanged() }
    @objc private func screenChanged() {
        if let window, let screen { window.setFrame(Quiet.place(on: screen), display: true) }
        warmLater(2)
        placeHandle()
    }

    @objc private func lookChanged() {
        warmLater(2)                                                    // an open panel keeps its look until it is closed
        placeHandle()
    }

    // MARK: the handle

    private func placeHandle() {
        let all = UserDefaults.standard, mode = HandleMode(rawValue: store.integer(forKey: "Handle")) ?? .automatic
        guard sessionVisible, window == nil, let screen, let look = handleWanted(mode, NSApp.currentSystemPresentationOptions, barHides: all.bool(forKey: "_HIHideMenuBar"), barInFullScreen: all.bool(forKey: "AppleMenuBarVisibleInFullscreen"), upright: screen.frame.height > screen.frame.width) else {
            handle?.orderOut(nil)
            return
        }
        let glass = glassNow(store) && !store.bool(forKey: "HandleSolid")
        if handle != nil, glass != handleGlass || look != handleLook { handle?.orderOut(nil); handle = nil }
        handleGlass = glass
        handleLook = look
        let size = Handle.size(look), room = screen.frame
        let part = (store.object(forKey: "HandlePlace") as? Double).flatMap { (0...1).contains($0) ? $0 : nil } ?? 0.72       // of the height, from below; the keyboard's own handle sits low
        let bar = handle ?? {
            let new = Quiet(.statusBar), view = Handle(look, glass: glass)
            new.backgroundColor = .clear
            new.ignoresMouseEvents = false
            view.setAccessibilityElement(true)
            view.setAccessibilityLabel("Open Tablet Controls")
            view.open = { [weak self] in self?.show() }
            view.moved = { [weak self] by, ended in self?.moveHandle(by, ended) }
            new.contentView = view
            return new
        }()
        handle = bar
        others = keyboardsHandle(room)
        let y = beside(room.minY + room.height * part - size.height / 2, size.height, others.map { $0.minY...$0.maxY }, (room.minY + 40)...(room.maxY - 40))
        bar.setFrame(NSRect(x: room.maxX - size.width, y: y, width: size.width, height: size.height), display: true)
        bar.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak bar] in bar?.keepTaps() }
    }
    /// While the keys are there its handle is away and comes back to the same place, so ours need not move meanwhile.
    private func keyboardsHandle(_ room: NSRect) -> NSRect? {
        let programs = KeyboardTalk.programs
        if programs.isEmpty { return nil }
        let windows = KeyboardTalk.windows(), top = NSScreen.screens.first?.frame.maxY ?? room.maxY
        return KeyboardTalk.handle(windows, programs, room: room, top: top) ?? (KeyboardTalk.isShown(windows, programs) ? others : nil)
    }
    private func moveHandle(_ by: CGFloat, _ ended: Bool) {
        guard let handle, let room = screen?.frame else { return }
        dragging = !ended
        var frame = handle.frame
        frame.origin.y = min(max(frame.minY + by, room.minY + 40), room.maxY - frame.height - 40)
        handle.setFrame(frame, display: true)
        if ended, room.height > 0 { store.set(Double((frame.midY - room.minY) / room.height), forKey: "HandlePlace"); placeHandle() }
    }

    // MARK: reading

    private func quick(sample: Bool = true) -> Reading {
        guard window != nil, sessionVisible else { return Reading() }
        var r = Reading()
        if turning.screen.way != nil { r.rotation = .init(locked: turning.locked, follows: turning.there) }
        if Parts.there(Place.keyboard) {
            var k = KeyboardTalk.settings()
            k.running = slow.keyboardRunning || asked == 0
            k.shown = KeyboardTalk.shown()
            r.keyboard = k
        }
        r.pin = slow.pin
        r.rays = slow.rays
        r.addons = slow.addons
        if let text = Kernel.text("kern.tb321fu_charge"), let now = Charging(text) {
            r.charge = .init(state: now, trouble: chargeTrouble)

        }
        r.full = Kernel.number("kern.tb321fu_full")
        r.cover = coverMine ? Kernel.number(Keeper.cover).map { $0 == Keeper.coverOn } : nil
        r.curve = Kernel.number("debug.tb321fu_curve")
        if sample { lastPower=Kernel.text("kern.tb321fu_power_cached").flatMap(Power.init); lastDegrees=VisibleMetrics.battery(); lastMetrics=measurements.read() }
        r.power=lastPower; r.degrees=lastDegrees; r.metrics=lastMetrics
        r.acSleep = acStatus
        r.acStandbyEnabled = store.bool(forKey: acStandbyOptInKey)
        r.version = Self.version
        r.handle = HandleMode(rawValue: store.integer(forKey: "Handle")) ?? .automatic
        if Self.oldTurner() { r.note = "The old Turn Screen is still running. Rotation and charging are left to it." }
        if noteUntil > Date() { r.note = model.now.note }
        return r
    }
    static let version: String = {
        let own = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?", system = ProcessInfo.processInfo.operatingSystemVersion
        let kernel = Kernel.text("kern.uuid").map { ", kernel " + $0.prefix(8) } ?? ""
        return "Tablet Controls \(own), macOS \(system.majorVersion).\(system.minorVersion)" + (system.patchVersion > 0 ? ".\(system.patchVersion)" : "") + " (\(Kernel.text("kern.osversion") ?? "?"))" + kernel
    }()
    private func tick() {
        guard window != nil, sessionVisible else { return }
        asked += 1
        model.take(quick())
        if asked % 4 == 0 { lookSlowly() }
    }
    private func lookSlowly() {
        if looking || window == nil || !sessionVisible { return }
        let gen=generation
        let refreshAC=acReadGeneration != gen
        if refreshAC { acReadGeneration=gen }
        looking = true
        slowly.async { [weak self] in
            guard let self else { return }
            var now = Slow()
            let ac=refreshAC ? self.acControl.status() : nil
            now.keyboardRunning = Parts.there(Place.keyboard) && Launchd.running(Place.keyboard)
            if let s = ask(["cmd": "status"]) { now.pin = .init(on: s["authdbEnabled"] as? Bool ?? false, lockOnSleep: lockOnSleep, rescued: s["rescued"] as? Bool ?? false) }
            now.addons = Parts.addonsNow(store)
            if raysSupported == nil { raysSupported = RayList.supported(); if raysSupported == true { apps = RayList.installed() } }
            if raysSupported == true { now.rays = RayList.reading(RayList.now(), apps) }
            DispatchQueue.main.async {
                self.looking = false
                guard self.window != nil, self.sessionVisible, self.generation == gen else { return }
                self.slow = now
                if refreshAC { self.acStatus=ac }
                self.asked = max(self.asked, 1)
                self.model.take(self.quick(sample:false))
            }
        }
    }

    // MARK: doing

    private func note(_ text: String) { noteUntil = Date(timeIntervalSinceNow: 6); model.now.note = text }
    private func fulfil(_ wish: Wish) {
        switch wish {
        case .close: close(keyboard: true)
        case .rotationLock(let on): turning.lock(on)
        case .turn(let by): turning.quarter(by)
        case .keyboardShown(let on): KeyboardTalk.say(on ? "show" : "hide"); keep.shown = on; if on { close(keyboard: true) }
        case .keyboardSet(let setting): KeyboardTalk.say(setting.command)
        case .keyboardRunning(let on):
            slow.keyboardRunning = on
            keep.shown = nil
            background { if on { return Parts.startKeyboard() } else { Launchd.stop(Place.keyboard); return nil } }
        case .keyboardRestart:
            keep.shown = nil
            background { Launchd.restart(Place.keyboard, Parts.plist(Place.keyboard)) }
        case .keyboardAllow: NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!); close()
        case .lockNow:
            close()
            if locking { return }
            locking = true
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) {
                let done = lockNow()
                DispatchQueue.main.asyncAfter(deadline: .now() + (done ? 3 : 0)) { self.locking = false; if !done { self.show(); self.note("Could not lock now.") } }
            }
        case .pinWindow:
            let p = Process()
            p.executableURL = Bundle.main.executableURL
            p.arguments = ["--pin"]
            do { try p.run(); close() } catch { note("The PIN window does not open.") }
        case .lockOnSleep(let on): lockOnSleep = on; slow.pin?.lockOnSleep = on
        case .limit(let n): switchCharge(Keeper.limit, n)
        case .passthrough(let on): switchCharge(Keeper.way, on ? 1 : 0)
        case .acSleep(let on):
            guard !acBusy else { return }; acBusy=true
            if !on {
                _=setACStandbyGuard(0)
                store.set(false,forKey:acStandbyOptInKey)
                // An externally-set AC idle timeout may have no recorded original value.
                // In that case stop only our assertion, never invent a timeout.
                acStatus=acControl.status()
                if acStatus?.restorable == true { acStatus=acControl.set(false) }
            } else {
                acStatus=acControl.set(true)
                if acStatus?.enabled == true && setACStandbyGuard(1)==1 {
                    store.set(true,forKey:acStandbyOptInKey)
                } else {
                    _=setACStandbyGuard(0); store.set(false,forKey:acStandbyOptInKey)
                    if acStatus?.enabled == true { acStatus?.trouble="Native AC standby guard is unavailable." }
                }
            }
            acBusy=false
            if window != nil { model.take(quick(sample:false)) }
        case .full(let seconds):
            let error = Kernel.write("kern.tb321fu_full", min(max(seconds, 0), 120))
            if error != 0 { note("Not switched: " + String(cString: strerror(error))) }
        case .cover(let on):
            let trouble = keeper.set(Keeper.cover, on ? Keeper.coverOn : 0)
            if !trouble.isEmpty { note("Not switched: " + trouble) } else if on {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in let gone = keeper.coverHeld(Kernel.number(Keeper.cover)); if !gone.isEmpty { note(gone) } }
            }
        case .rays(let id, let on):
            slow.rays = model.now.rays
            background { RayList.set(id, on) ? nil : "The list was not written." }
        case .addon(let id, let on):
            guard let one = slow.addons.first(where: { $0.id == id }) else { return }
            Parts.mark("AddOnsOff", id, !on, store)
            slow.addons = model.now.addons
            background { if on { return Launchd.start(one.job, Parts.agent(one)) } else { Launchd.stop(one.job); return nil } }
        case .addonTile(let id, let on):
            slow.addons = model.now.addons
            Parts.mark("AddOnTiles", id, on, store)
        case .addonAllow(let name):
            if let pane = AddOn.panes[name] { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane)!); close() }
        case .addonRemove(let id):
            guard let one = slow.addons.first(where: { $0.id == id }) else { return }
            slow.addons = model.now.addons
            background { [store] in
                if let trouble = Parts.remove(one) { return trouble }
                for key in ["AddOnsOff", "AddOnTiles"] { Parts.mark(key, id, false, store) }
                return nil
            }
        case .addonSet(let id, let key, let value):
            guard let one = slow.addons.first(where: { $0.id == id }) else { return }
            slow.addons = model.now.addons
            let new: CFPropertyList = switch value { case .yes(let on): on as CFBoolean; case .number(let n): n as CFNumber }
            CFPreferencesSetAppValue(key as CFString, new, one.domain as CFString)
            CFPreferencesAppSynchronize(one.domain as CFString)
        case .handle(let mode): store.set(mode.rawValue, forKey: "Handle"); placeHandle()
        }
    }
    private func switchCharge(_ name: String, _ value: Int) {
        if Self.oldTurner() { return note("The old Turn Screen still has the charging switches.") }
        chargeTrouble = keeper.set(name, value)
        if !chargeTrouble.isEmpty { note("Not switched: " + chargeTrouble) }
    }
    private func background(_ work: @escaping () -> String?) {
        slowly.async { [weak self] in
            let trouble = work()
            DispatchQueue.main.async { if let trouble { self?.note(trouble) }; if self?.window != nil { self?.lookSlowly() } }
        }
    }
    func startACStandby() {
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(allowACSleep),name:acStandbyAllowSleep,object:nil,suspensionBehavior:.deliverImmediately)
        if store.bool(forKey:acStandbyOptInKey) {
            if acControl.status()?.enabled != true || setACStandbyGuard(1) != 1 {
                _=setACStandbyGuard(0); store.set(false,forKey:acStandbyOptInKey)
            }
        }
    }
    @objc private func allowACSleep() { _=releaseACStandbyGuard() }
    @objc private func partsChanged() { let store = store; slowly.async { Parts.startAll(store) } }
}

/// One copy only; the lock ends with the process. nil: another one has it.
func onlyOne() -> Int32? {
    try? FileManager.default.createDirectory(at: Place.support, withIntermediateDirectories: true)
    let file = open(Place.lock.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
    guard file >= 0 else { return -1 }                                  // no lock is better than no panel
    if flock(file, LOCK_EX | LOCK_NB) == 0 { return file }
    close(file)
    return nil
}

let words = CommandLine.arguments
if words.contains("--allow-ac-sleep") {
    DistributedNotificationCenter.default().postNotificationName(acStandbyAllowSleep,object:nil,userInfo:nil,deliverImmediately:true)
    exit(0)
}
if words.contains("--preview") || words.contains("--compare") { Preview.run(words) }     // before anything that starts, locks or reads something
if words.contains("--look") {
    print(Hub.version)
    print("rotation: held", held() ?? -1, "picture", Screen().way ?? -1)
    for name in ["kern.tb321fu_charge", "kern.tb321fu_power_cached"] { print(name + ":", Kernel.text(name) ?? "not there") }
    for name in ["kern.tb321fu_charge_limit", "kern.tb321fu_charge_bypass", "kern.tb321fu_full", "debug.tb321fu_curve"] { print(name + ":", Kernel.number(name).map(String.init) ?? "not there") }
    print("\(Keeper.cover):", Kernel.number(Keeper.cover).map(String.init) ?? "not there", Kernel.mayWrite(Keeper.cover) ? "- this person may set it" : "- this person may not set it, no tile")
    print("understood:", Kernel.text("kern.tb321fu_charge").flatMap(Charging.init)?.line ?? "-", Kernel.text("kern.tb321fu_power_cached").flatMap(Power.init) as Any)
    for job in [Place.keyboard, Place.pin] { print(job + ":", Parts.there(job) ? "part," : "no part,", Launchd.running(job) ? "running" : "not running") }
    print("keyboard's program:", KeyboardTalk.programs, KeyboardTalk.shown() ? "shown" : "not shown")
    let plugins = Parts.addonsNow(.standard)
    for name in AddOn.folders(in: Place.addons) {
        guard let one = plugins.first(where: { $0.id == name }) else { print("plugin \(name): its files are not understood, see README"); continue }
        print("plugin \(name):", one.job + ",", one.on ? "switched on," : "switched off,", one.running ? "running" : "not running", one.permissions.map { ", \($0.name) \($0.given.map { $0 ? "yes" : "no" } ?? "not known")" }.joined(), one.tile ? ", on the main page" : "")
    }
    print("icons:", !Parts.there(Place.keyboard) ? "no keyboard," : KeyboardTalk.iconHidden() ? "the keyboard's is hidden," : "the keyboard's is NOT hidden,", Hub.oldTurner() ? "the old Turn Screen still runs" : "no old Turn Screen")
    if let screen = builtInScreen() {
        let all = UserDefaults.standard, mode = HandleMode(rawValue: all.integer(forKey: "Handle")) ?? .automatic, look = handleWanted(mode, [], barHides: all.bool(forKey: "_HIHideMenuBar"), barInFullScreen: false, upright: screen.frame.height > screen.frame.width)
        print("screen:", Int(screen.frame.width), "x", Int(screen.frame.height), "- handle, when no app is in full screen:", look.map { $0 == .bar ? "bar" : "button" } ?? "none")
    }
    print("PIN service:", ask(["cmd": "status"]) == nil ? "does not answer" : "answers", "; ray tracing list known to the driver:", RayList.supported())
    exit(0)
}
if words.contains("--check") {
    func icons() -> [String] {
        (Parts.there(Place.keyboard) && !KeyboardTalk.iconHidden() ? ["the keyboard's icon is not hidden"] : []) + (Hub.oldTurner() ? ["the old Turn Screen still runs, with its icons"] : [])
    }
    var left: [String] = []
    for _ in 0..<20 {
        left = [Place.keyboard, Place.pin].filter(Parts.there).map { ($0, Parts.plist($0)) }.map { Launchd.trouble($0.0, $0.1) }.filter { !$0.isEmpty } + icons()
        if left.isEmpty {
            Thread.sleep(forTimeInterval: 1.5)                          // the keyboard has made its icon by now
            left = icons()
            for one in Parts.addons() where !Parts.off(.standard).contains(one.id) { let trouble = Launchd.trouble(one.job, Parts.agent(one)); if !trouble.isEmpty { print("plugin \(one.id): \(trouble)") } }      // said, but no reason to refuse the panel
            if left.isEmpty { print("all parts run from their places; the old icons are switched off"); exit(0) }
        }
        Thread.sleep(forTimeInterval: 0.5)
    }
    print(left.joined(separator: "\n"))
    exit(1)
}
if words.contains("--take-over") {
    takeOver(from: { CFPreferencesCopyAppValue($0 as CFString, "local.turnscreen" as CFString) }, to: .standard)
    exit(UserDefaults.standard.synchronize() ? 0 : 1)
}
if words.contains("--pin") {
    let program = PinProgram()
    NSApplication.shared.delegate = program
    NSApp.setActivationPolicy(.accessory)
    withExtendedLifetime(program) { NSApp.run() }
    exit(0)
}
guard let lock = onlyOne() else {
    if !words.contains("--login") { DistributedNotificationCenter.default().postNotificationName(openPanel, object: nil, userInfo: nil, deliverImmediately: true) }
    exit(0)
}
Parts.startAll(.standard)                                               // before any window or icon: the keyboard must come even if the rest fails
let hub = Hub()
NSApplication.shared.delegate = hub
NSApp.setActivationPolicy(.accessory)
hub.startACStandby()
NSApp.run()
_ = lock
