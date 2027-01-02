// SPDX-License-Identifier: BSD-2-Clause-Patent
import Foundation
import AppKit
struct ACPowerProfile: Equatable {
    let acSleep: Int, batterySleep: Int, acDisplay: Int, batteryDisplay: Int
    init?(_ text: String) {
        var section = 0, fields: [String:Int] = [:]
        for raw in text.split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line == "AC Power:" { section = 1; continue }
            if line == "Battery Power:" { section = 2; continue }
            if line.hasSuffix(":") { section = 0; continue }
            let words = line.split(whereSeparator: { $0.isWhitespace })
            guard section != 0, words.count == 2, ["sleep","displaysleep"].contains(String(words[0])) else { continue }
            let key = String(section) + String(words[0])
            guard fields[key] == nil, let value = Int(words[1]), (0...1440).contains(value) else { return nil }
            fields[key] = value
        }
        guard let a=fields["1sleep"], let b=fields["2sleep"], let c=fields["1displaysleep"], let e=fields["2displaysleep"] else { return nil }
        acSleep=a; batterySleep=b; acDisplay=c; batteryDisplay=e
    }
    func sameOther(_ b: ACPowerProfile) -> Bool { batterySleep == b.batterySleep && acDisplay == b.acDisplay && batteryDisplay == b.batteryDisplay }
}
struct ACSleepStatus: Equatable { var enabled: Bool, restorable: Bool, trouble = "" }
final class ACSleepControl {
    let store: UserDefaults
    private let key = "ACSleepPreviousV1"
    init(store: UserDefaults) { self.store = store }
    private var previous: Int? { guard let n=store.object(forKey:key) as? Int, (1...1440).contains(n) else { return nil }; return n }
    static func nativeRead() -> ACPowerProfile? {
        let p=Process(), pipe=Pipe(); p.executableURL=URL(fileURLWithPath:"/usr/bin/pmset");p.arguments=["-g","custom"];p.standardOutput=pipe;p.standardError=FileHandle.nullDevice
        do { try p.run(); let data=pipe.fileHandleForReading.readDataToEndOfFile();p.waitUntilExit();guard p.terminationStatus == 0 else{return nil};return ACPowerProfile(String(decoding:data,as:UTF8.self)) } catch{return nil}
    }
    func status() -> ACSleepStatus? {
        guard let p=Self.nativeRead() else {return nil}
        return .init(enabled:p.acSleep==0,restorable:previous != nil)
    }
    static func guardedCommand(target:Int, before p:ACPowerProfile) -> String? {
        guard (0...1440).contains(target) else{return nil}
        let check = "/^[[:space:]]*AC Power:/ {s=1;next} /^[[:space:]]*Battery Power:/ {s=2;next} /:[[:space:]]*$/ {s=0;next} s==1 && $1==\"sleep\" {a=$2;na++} s==2 && $1==\"sleep\" {b=$2;nb++} s==1 && $1==\"displaysleep\" {c=$2;nc++} s==2 && $1==\"displaysleep\" {d=$2;nd++} END {if(na!=1||nb!=1||nc!=1||nd!=1||a!~/^[0-9]+$/||b!~/^[0-9]+$/||c!~/^[0-9]+$/||d!~/^[0-9]+$/||a!=A||b!=B||c!=C||d!=D)exit 71}"
        return "/usr/bin/pmset -g custom | /usr/bin/awk -v A=\(p.acSleep) -v B=\(p.batterySleep) -v C=\(p.acDisplay) -v D=\(p.batteryDisplay) '\(check)' && /usr/bin/pmset -c sleep \(target)"
    }
    func set(_ enabled:Bool) -> ACSleepStatus? {
        guard let before=Self.nativeRead() else{return nil}
        let was=ACSleepStatus(enabled:before.acSleep==0,restorable:previous != nil)
        if was.enabled == enabled {return was}
        guard let target=enabled ? 0 : previous,let command=Self.guardedCommand(target:target,before:before) else {return .init(enabled:was.enabled,restorable:was.restorable,trouble:"The previous AC plan is not known. Use System Settings to choose it.")}
        if enabled { store.set(before.acSleep,forKey:key) }
        let quoted=command.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"")
        var error:NSDictionary?
        let script=NSAppleScript(source:"do shell script \""+quoted+"\" with administrator privileges")
        _=script?.executeAndReturnError(&error)
        guard let after=Self.nativeRead(),after.acSleep == target,before.sameOther(after) else {
            if enabled && Self.nativeRead() == before { store.removeObject(forKey:key) }
            return status().map { var s=$0;s.trouble="Not switched: cancelled, changed externally or could not verify the power plan.";return s }
        }
        if !enabled { store.removeObject(forKey:key) }
        return .init(enabled:after.acSleep==0,restorable:previous != nil)
    }
}

// This opt-in is separate from pmset's current value so an existing externally-set sleep=0
// never turns on a demand-sleep assertion merely by updating/restarting the app.
let acStandbyOptInKey = "ACStandbyGuardEnabledV1"
let acStandbyAllowSleep = Notification.Name("local.tablet-controls.ac-allow-sleep")
@_silgen_name("tc_ac_standby_enable") func setACStandbyGuard(_ enabled:Int32)->Int32
@_silgen_name("tc_ac_standby_release") func releaseACStandbyGuard()->Int32
