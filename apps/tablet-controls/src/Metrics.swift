// SPDX-License-Identifier: BSD-2-Clause-Patent
import Foundation
import Darwin
import IOKit

@_silgen_name("tc_thermal_cached_v1") func parseCachedThermal(_ data: UnsafePointer<UInt8>, _ len: Int, _ now: UInt64, _ age: UInt64, _ out: UnsafeMutablePointer<Int64>) -> Int32
struct Metrics: Equatable {
    var soc: Int?, cpu: Int?, gpu: Int?, cpuUse: Int?, ufsCommands: Int?
    var socCount = 0, cpuCount = 0, gpuCount = 0
}
final class VisibleMetrics {
    private var previous: [UInt32]?
    private var ufsPrevious: (UInt64,UInt64)?
    func reset() { previous = nil; ufsPrevious=nil }
    private func ufsRate() -> Int? {
        guard let text=Kernel.text("kern.tb321fu_ufs_stats"),let part=text.split(separator:" ").first(where:{$0.hasPrefix("commands=")}),let commands=UInt64(part.dropFirst(9)) else { ufsPrevious=nil;return nil }
        let now=DispatchTime.now().uptimeNanoseconds
        defer { ufsPrevious=(commands,now) }
        guard let (old,t)=ufsPrevious,commands>=old,now>t,now-t>=1_000_000_000,now-t<=10_000_000_000,commands-old<10_000_000 else{return nil}
        return Int((Double(commands-old)*1_000_000_000/Double(now-t)).rounded())
    }
    private func cpuUse() -> Int? {
        var info = host_cpu_load_info_data_t()
        let capacity = MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size
        var count = mach_msg_type_number_t(capacity)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let rc = withUnsafeMutablePointer(to: &info) { p in p.withMemoryRebound(to: integer_t.self, capacity: capacity) {
            host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
        } }
        guard rc == KERN_SUCCESS, count == 4 else { previous = nil; return nil }
        let t = info.cpu_ticks
        let next = [t.0,t.1,t.2,t.3]
        defer { previous = next }
        guard let p = previous else { return nil }
        let delta = zip(next,p).map { UInt64($0.0 &- $0.1) }
        let all = delta.reduce(0,+)
        guard all > 0, all < 100_000_000 else { return nil }
        return Int(((all - delta[2]) * 100 + all/2) / all)
    }
    func read() -> Metrics {
        var m = Metrics()
        m.cpuUse = cpuUse(); m.ufsCommands=ufsRate()
        var bytes = [UInt8](repeating: 0,count: 40), size = 40
        let rc = bytes.withUnsafeMutableBytes { sysctlbyname("kern.tb321fu_thermal_cached", $0.baseAddress, &size, nil, 0) }
        guard rc == 0, size == 40 else { return m }
        var timebase = mach_timebase_info_data_t()
        guard mach_timebase_info(&timebase) == KERN_SUCCESS, timebase.numer > 0 else { return m }
        let age = 2_000_000_000 * UInt64(timebase.denom) / UInt64(timebase.numer)
        var out = [Int64](repeating: 0,count: 6)
        let ok = bytes.withUnsafeBufferPointer { b in out.withUnsafeMutableBufferPointer { o in
            parseCachedThermal(b.baseAddress!, b.count, mach_continuous_time(),age,o.baseAddress!)
        } }
        guard ok == 1 else { return m }
        func degrees(_ v: Int64) -> Int? { v == Int64(Int32.min) ? nil : Int((Double(v) / 10).rounded()) }
        m.soc=degrees(out[0]); m.cpu=degrees(out[1]); m.gpu=degrees(out[2])
        m.socCount=Int(out[3]); m.cpuCount=Int(out[4]); m.gpuCount=Int(out[5])
        return m
    }
    static func battery() -> Double? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("Tb321fuBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard let raw = IORegistryEntryCreateCFProperty(service,"Temperature" as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? NSNumber else { return nil }
        let c = raw.doubleValue / 10 - 273.15
        return (-40...150).contains(c) ? c : nil
    }
}
