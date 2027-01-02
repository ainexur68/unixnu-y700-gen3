// SPDX-License-Identifier: BSD-2-Clause-Patent
// The PIN: locking, and the window to set it. Taken from PIN Lock (../pin-lock/app/main.swift). It talks to the root helper opd-unlockd, which checks the Mac password itself.
// The window runs as a program of its own (tablet-controls --pin) that ends when it is closed, so that nothing typed there stays in the panel's memory.
import SwiftUI

private let settings = UserDefaults(suiteName: "local.pinlock.settings")!
var lockOnSleep: Bool {                                                // read by PIN Lock's own agent at each sleep
    get { settings.object(forKey: "LockOnSleep") as? Bool ?? true }
    set { settings.set(newValue, forKey: "LockOnSleep") }
}

/// One question to the helper; nil when it does not answer.
func ask(_ question: [String: Any]) -> [String: Any]? {
    let s = socket(AF_UNIX, SOCK_STREAM, 0)
    guard s >= 0 else { return nil }
    defer { close(s) }
    var on: Int32 = 1, wait = timeval(tv_sec: 10, tv_usec: 0)
    setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &on, 4)
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
    var a = sockaddr_un()
    a.sun_family = sa_family_t(AF_UNIX)
    withUnsafeMutableBytes(of: &a.sun_path) { $0.copyBytes(from: Array("/var/run/org.unixnu.opdunlock.sock".utf8)) }
    let there = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(s, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
    guard there == 0, var line = try? JSONSerialization.data(withJSONObject: question, options: .withoutEscapingSlashes) else { return nil }
    line.append(10)
    guard line.withUnsafeBytes({ write(s, $0.baseAddress, $0.count) }) == line.count else { return nil }
    var all = Data(), part = [UInt8](repeating: 0, count: 4096)
    while !all.contains(10), all.count < 65536 {
        let n = read(s, &part, part.count)
        if n <= 0 { break }
        all.append(contentsOf: part[0..<n])
    }
    return (try? JSONSerialization.jsonObject(with: all)) as? [String: Any]
}

/// nil: all right.
func pinProblem(_ pin: String, _ again: String) -> String? {
    if !(4...8).contains(pin.count) || !pin.allSatisfy({ $0.isASCII && $0.isNumber }) { return "The PIN needs 4 to 8 digits." }
    if Set(pin).count == 1 || "01234567890".contains(pin) || "09876543210".contains(pin) { return "That PIN is too easy to guess." }
    return pin == again ? nil : "The two PINs are not the same."
}
func said(_ answer: [String: Any]?) -> String? {
    guard let answer else { return "The lock service does not answer." }
    if answer["ok"] as? Bool == true { return nil }
    switch answer["error"] as? String {
    case "invalid_macos_password": return "That is not your Mac password."
    case let e?: return "Did not work: \(e) \(answer["detail"] as? String ?? "")"
    default: return "Did not work."
    }
}

/// Is this person's desktop on the screen and open?
func onScreen() -> Bool {
    let s = CGSessionCopyCurrentDictionary() as? [String: Any]
    return s?["kCGSSessionOnConsoleKey"] as? Bool == true && s?["CGSSessionScreenIsLocked"] as? Bool != true
}

/// Locks this desktop like Control-Command-Q does; the PIN screen comes over it. One request at a time.
@discardableResult func lockNow() -> Bool {
    guard onScreen(), ask(["cmd": "status"])?["authdbEnabled"] as? Bool == true,
          let h = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/A/login", RTLD_LAZY), let f = dlsym(h, "SACLockScreenImmediate"),
          ask(["cmd": "claim_lock"])?["ok"] as? Bool == true else { return false }
    _ = unsafeBitCast(f, to: (@convention(c) () -> Int32).self)()
    return true
}

// MARK: - the window

struct PinField: View {
    let title: String
    @Binding var text: String
    var body: some View { SecureField(title, text: $text).textFieldStyle(.roundedBorder).controlSize(.extraLarge).font(.title2) }
}
struct PinView: View {
    var preview = false                     // for the pictures: asks and sets nothing
    @TCState private var on = false
    @TCState private var there = true
    @TCState private var atStart = false
    @TCState private var rescued = false
    @TCState private var password = ""
    @TCState private var pin = ""
    @TCState private var again = ""
    @TCState private var message = ""
    @TCState private var bad = false
    @TCState private var busy = false
    func refresh() {
        if preview { return }
        let s = ask(["cmd": "status"])
        there = s != nil
        on = s?["authdbEnabled"] as? Bool ?? false
        atStart = on && s?["autoLoginEnabled"] as? Bool == false
        rescued = s?["rescued"] as? Bool ?? false
    }
    func tell(_ problem: String?, _ good: String) { message = problem ?? good; bad = problem != nil }
    func work(_ steps: @escaping () -> String?, _ good: String, then: @escaping (Bool) -> Void = { _ in }) {
        busy = true
        DispatchQueue.global().async {
            let problem = steps()
            DispatchQueue.main.async { busy = false; tell(problem, good); then(problem == nil); refresh() }
        }
    }
    func save() {
        if preview { return tell("Only a preview. Nothing is set.", "") }
        if password.isEmpty { return tell("Your Mac password is needed too.", "") }
        if let p = pinProblem(pin, again) { return tell(p, "") }
        let word = password, code = pin, start = atStart
        work({
            if let p = said(ask(["cmd": "setup_pin", "username": NSUserName(), "password": word, "secret": code])) { return p }
            return said(ask(["cmd": "enable_authdb", "username": NSUserName(), "password": word, "atStart": start]))
        }, "Your PIN is set.") { ok in
            password = ""
            if ok { pin = ""; again = "" }
        }
    }
    func change(start: Bool) {
        let word = password
        work({ said(ask(["cmd": "enable_authdb", "username": NSUserName(), "password": word, "atStart": start])) },
             start ? "The tablet asks for the PIN when it starts." : "The tablet starts without asking.") { _ in password = "" }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(on ? "Change the PIN" : "Set a PIN").font(.title.bold())
            if !there { Text("The lock service is not running.").foregroundStyle(.red) }
            if rescued { Text("The PIN screen did not come up, so the normal login was put back.").foregroundStyle(.orange) }
            PinField(title: "New PIN (6 or more digits is better)", text: $pin)
            PinField(title: "New PIN again", text: $again)
            PinField(title: "Your Mac password", text: $password).onSubmit(save)
            HStack(spacing: 12) {
                Button(on ? "Change PIN" : "Set PIN", action: save).buttonStyle(.borderedProminent)
                if on { Button(atStart ? "Don't ask at start" : "Ask at start too") { change(start: !atStart) }.disabled(password.isEmpty) }
                if busy { ProgressView().controlSize(.small) }
                Spacer()
                // The helper takes this only from PIN Lock itself, so that program does it.
                if on { Button("Turn the PIN off…") { NSWorkspace.shared.open(URL(filePath: "/Applications/PIN Lock.app")); NSApp.terminate(nil) } }
            }.controlSize(.extraLarge)
            Text(message).foregroundStyle(bad ? .red : .green).frame(minHeight: 20)
            Text("Your password always works on the lock screen too. After 10 wrong PINs only the password works. To ask at the start or not needs only the password.")
                .font(.callout).foregroundStyle(.primary.opacity(0.6)).fixedSize(horizontal: false, vertical: true)
        }.padding(24).frame(width: 600).disabled(busy).onAppear(perform: refresh)
    }
}
/// The window for the PIN: an ordinary one, because one types in it; glass is for controls.
func pinWindow(preview: Bool = false) -> NSWindow {
    let view = NSHostingView(rootView: PinView(preview: preview))
    let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: [.titled, .closable], backing: .buffered, defer: false)
    window.title = "PIN"
    window.isReleasedWhenClosed = false
    window.contentView = view
    window.setContentSize(view.fittingSize)
    window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    return window
}
final class PinProgram: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    func applicationDidFinishLaunching(_: Notification) {
        window = pinWindow()
        if let space = NSScreen.main?.visibleFrame { window.setFrameTopLeftPoint(NSPoint(x: space.midX - window.frame.width / 2, y: space.maxY - 16)) }   // the touch keyboard comes from below
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool { true }
}
