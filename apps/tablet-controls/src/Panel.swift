// SPDX-License-Identifier: BSD-2-Clause-Patent
// What one sees: large tiles, and a page of settings behind those with an arrow. Sizes are for a finger and for an arm's length.
// Liquid Glass, the system's own and nothing painted over it: each tile is a piece of glass over the desktop with no plate behind; a page is one sheet of glass with plain rows and the system's controls on it,
// because glass must not lie on glass. A tile's glass grows into its page. The system draws it whole only in a window that has the focus, see Quiet. Reduce Transparency and Increase Contrast are the system's business.
// Solid: one plate behind everything, only with the setting Look = solid, for a tablet whose graphics are too slow for glass.
import SwiftUI

private func L(_ english: String) -> String {
    guard Locale.preferredLanguages.first?.hasPrefix("zh") == true else { return english }
    return panelWords[english] ?? english
}
private let panelWords: [String: String] = [
    "It types nothing? Allow it…": "无法输入？授权…",
    "Only while plugged in and the display is actually off. Waking the display releases the hold; manual sleep remains available when awake. Battery and display settings are untouched.": "仅接电且屏幕实际熄灭时保持唤醒。亮屏释放；亮屏时可手动睡眠。不修改电池及显示设置。",
    "The existing AC timeout has no saved prior value; turning off this switch releases only our hold.": "原接电睡眠超时没有保存值；关闭时仅释放此组件的唤醒保持。",
    "Temperatures are maximum valid hardware sensors, not skin temperature. * Partial sensor coverage. UFS cmd/s counts driver commands, not throughput or utilization. UFS temperature and GPU utilization are unavailable until verified.": "温度为有效硬件传感器峰值，并非外壳温度。* 表示覆盖不完整。UFS 指令/秒不等同吞吐量或占用率；未经验证的 UFS 温度及 GPU 占用显示 N/A。",
    "Passthrough: the battery rests and the charger feeds the tablet. It begins above 20 %.": "旁路供电时由充电器为设备供电，电池暂停充放电；电量高于 20% 时启用。",
    "Handle at the right edge that opens this panel. When needed: in full screen, and upright, where the menu bar has no room for the icon.": "通过屏幕右缘把手打开面板。需要时：全屏或竖屏菜单栏空间不足时显示。",
    "Opening the app Tablet Controls shows this panel too.": "打开平板控制应用也能显示面板。",
    "Better light and shadows in games that can do it. It is slower. A change counts when the app is started again.": "改善支持光追的游戏光影，可能降低性能；重启对应应用后生效。",
    "No plugins are installed. A plugin comes as a package of its own and is installed by its own script.": "尚未安装插件；插件通过自己的安装包与脚本安装。",
    "Each is a program of its own. Switched off, it does not run and does not start at login.": "插件独立运行；关闭后不会运行或随登录启动。",
    "Graphics: always at full speed.": "图形：始终全速。",
    "Graphics: slower at rest to save power, at full speed when there is work.": "图形：空闲节能，有任务时全速。",
    "Its program does not run.": "插件程序未运行。",
    "Settings": "设置",

    "Tablet Controls": "平板控制",
    "More": "更多",
    "Close": "关闭",
    "Back": "返回",
    "Battery": "电池",
    "Power": "功耗",
    "CPU load": "CPU 占用",
    "Battery temp": "电池温度",
    "SoC temp": "SoC 温度",
    "CPU temp": "CPU 温度",
    "GPU temp": "GPU 温度",
    "UFS commands": "UFS 指令",
    "GPU load": "GPU 占用",
    "UFS temp": "UFS 温度",
    "Display & input": "显示与输入",
    "Power & security": "电源与安全",
    "Advanced": "高级功能",
    "Rotation": "自动旋转",
    "Locked": "已锁定",
    "Turns with the tablet": "随设备旋转",
    "Turn left": "左转",
    "Turn right": "右转",
    "Keyboard": "键盘",
    "Off. Tap to start it": "已关闭，点按开启",
    "Tap to hide it": "点按隐藏",
    "Tap to show it": "点按显示",
    "Automatic": "自动键盘",
    "Keyboard comes in text fields": "输入时弹出",
    "Keyboard only by hand": "手动显示",
    "Charging": "充电",
    "Full speed": "全速",
    "Always on": "始终开启",
    "Tap for two minutes": "开启 2 分钟",
    "Lock now": "立即锁屏",
    "PIN": "PIN 锁屏",
    "Opens with your PIN": "使用 PIN 解锁",
    "Was switched off for safety": "安全保护已关闭",
    "Off. Tap to set one": "点按设置 PIN",
    "Cover": "保护盖",
    "Sleeps when closed": "合盖睡眠",
    "Off": "关闭",
    "On": "开启",
    "Ray tracing": "光线追踪",
    "On for one app": "1 个应用已开启",
    "Plugins": "插件",
    "All off": "全部关闭",
    "All on": "全部开启",
    "Docked": "停靠",
    "Floating": "悬浮",
    "Split": "分离",
    "Comfortable": "舒适",
    "Pro, with arrow keys": "专业（方向键）",
    "Show it when a text field is tapped": "点按输入框时显示",
    "Stay away while a keyboard is connected": "连接键盘时隐藏",
    "Handle at the edge of the screen": "显示屏幕边缘把手",
    "Word suggestions": "词语建议",
    "Key clicks": "按键声音",
    "Quit until the next login": "退出至下次登录",
    "Restart": "重新启动",
    "Start the keyboard": "启动键盘",
    "Ask for the PIN after sleep": "睡眠后要求 PIN",
    "Change the PIN…": "更改 PIN…",
    "Set a PIN…": "设置 PIN…",
    "Your password always works on the lock screen too.": "锁屏时仍可使用系统密码。",
    "No limit": "不限",
    "Passthrough": "旁路供电",
    "When needed": "需要时",
    "Always": "始终",
    "Never": "从不",
    "Keep awake on AC with display off": "接电息屏时保持唤醒",
    "AC power plan not available.": "电源计划暂不可用。",
    "Partial sensor coverage": "传感器覆盖不完整",
    "Commands per second, not throughput": "每秒驱动指令，并非吞吐量",
    "Not available": "不可用",
    "Remove": "移除",
    "Tap again to remove it": "再次点按移除",
    "Show as a tile on the main page": "在主面板显示",
    "No other apps found.": "未找到其他应用。",
    "Battery not read yet": "尚未读取电池",
]
private func zh(_ english: String, _ chinese: String) -> String {
    Locale.preferredLanguages.first?.hasPrefix("zh") == true ? chinese : english
}
private func chargeWords(_ c: Charging?) -> String {
    guard let c else { return "N/A" }
    guard c.percent >= 0 else { return L("Battery not read yet") }
    let p = "\(c.percent)%"
    if !c.online { return c.limit > 0 || c.passthrough ? zh("Waiting for charger, "+p,"等待接电 · "+p) : zh("On battery, "+p,"电池供电 · "+p) }
    if c.resting { return c.hold == "passthrough" ? zh("Passthrough · "+p,"旁路供电 · "+p) : zh("Limit · "+p,"限充 · "+p) }
    if c.gaveUp && c.hold != "no" { return zh("Charger refused pause","充电器拒绝暂停") }
    if c.hold != "no" { return zh("Pausing · "+p,"暂停充电 · "+p) }
    let state = c.status == 1 ? zh("Charging","充电中") : c.status == 4 ? zh("Full","已充满") : zh("Not charging","未充电")
    return state+" · "+p
}


/// The line at the top. It has its own model, so that a new reading each second draws only that line and not the tiles.
struct Top: Equatable {
    var percent: Int?, watts: Double?, degrees: Int?
    var metrics: Metrics            // as they are shown, so that the same words are not drawn again
    init(_ r: Reading) {
        percent = (r.power.flatMap { $0.percent >= 0 ? Int($0.percent) : nil } ?? r.charge.map { $0.state.percent }).flatMap { $0 >= 0 ? $0 : nil }
        metrics = r.metrics
        watts = r.power.map { ($0.watts * 10).rounded() / 10 }
        degrees = r.degrees.map { Int($0.rounded()) }
    }
}
final class Status: ObservableObject { @Published var now = Top(Reading()) }

final class Model: ObservableObject {
    enum Page: Hashable { case tiles, keyboard, pin, charge, rays, plugins, addon(String), more }
    @Published var now = Reading()
    @Published var page = Page.tiles
    @Published var glass = false
    var moves = true                            // does a tile grow into its page? not with Reduce Motion
    let status = Status()
    /// A new reading. What did not change is not drawn again.
    func take(_ new: Reading) {
        let top = Top(new)
        if top != status.now { status.now = top }
        var rest = new
        rest.power = nil; rest.degrees = nil; rest.metrics = Metrics()
        if rest != now { now = rest }
    }
    var ask: (Wish) -> Void = { _ in }
    func wish(_ wish: Wish) {
        now.expect(wish)
        ask(wish)
    }
}

/// What one page shows. Only the page that is seen is told of a new reading.
final class Face: ObservableObject {
    let page: Model.Page
    @Published var now: Reading
    init(_ page: Model.Page, _ now: Reading) { self.page = page; self.now = now }
}
/// The pages behind the arrows that are there with this reading.
func pages(_ r: Reading) -> [Model.Page] {
    tiles(r).compactMap { switch $0 { case .keyboard: .keyboard; case .charge: .charge; case .lock: .pin; case .rays: .rays; default: nil } } + [.plugins] + r.addons.map { .addon($0.id) } + [.more]
}

enum Look {
    static let width: CGFloat = 420, gap: CGFloat = 8, tile: CGFloat = 68, row: CGFloat = 52, radius: CGFloat = 16, sheet: CGFloat = 24
    static let title = Font.system(size: 15, weight: .semibold), line = Font.system(size: 12), number = Font.system(size: 34, weight: .semibold, design: .rounded)
    static let fill = Color.primary.opacity(0.075)
    /// The colours of the round symbols of what is on, dark enough for a white symbol. Plain numbers: glass lets the system's own .green and .orange glow until the symbol is lost.
    static let red = Color(red: 0.90, green: 0.22, blue: 0.21), green = Color(red: 0.13, green: 0.62, blue: 0.27), orange = Color(red: 0.88, green: 0.45, blue: 0.0), purple = Color(red: 0.62, green: 0.29, blue: 0.85)
    static let merge: CGFloat = 8               // pieces of glass nearer than this flow together; less than the gap, so at rest each stands alone
    static let change = 0.3                     // seconds from a tile to its page
}
// CLT has the public SwiftUI types but may not ship SwiftUIMacros.
public typealias TCState<Value> = SwiftUI.State<Value>
private struct TCGlassyKey: EnvironmentKey { static let defaultValue = false }
private struct TCPlacedKey: EnvironmentKey { static var defaultValue: (Model.Page, CGRect) -> Void { { _, _ in } } }
private struct TCPressingKey: EnvironmentKey { static var defaultValue: (Bool) -> Void { { _ in } } }
extension EnvironmentValues {
    var glassy: Bool { get { self[TCGlassyKey.self] } set { self[TCGlassyKey.self] = newValue } }
    var placed: (Model.Page, CGRect) -> Void { get { self[TCPlacedKey.self] } set { self[TCPlacedKey.self] = newValue } }
    var pressing: (Bool) -> Void { get { self[TCPressingKey.self] } set { self[TCPressingKey.self] = newValue } }
}
/// The ground of one piece: glass that answers to a finger, darker or lighter and a little larger (macOS 27 does nothing by itself for SwiftUI's .interactive(), only for AppKit's glass), or a light fill on whatever is behind. page: the page this piece opens.
struct Plate<S: Shape>: ViewModifier {
    @Environment(\.glassy) private var glassy
    @Environment(\.placed) private var placed
    @Environment(\.colorScheme) private var scheme
    @TCState private var pressed = false
    let shape: S
    var fill = Look.fill, touch = true, page: Model.Page?
    func body(content: Content) -> some View {
        if !glassy { content.background(shape.fill(fill)) }
        else { content.environment(\.pressing) { if touch { pressed = $0 } }.glassEffect(.regular.tint(pressed ? (scheme == .dark ? Color.white.opacity(0.18) : .black.opacity(0.12)) : nil), in: shape)
            .scaleEffect(pressed ? 1.02 : 1).animation(.spring(duration: 0.25, bounce: 0.3), value: pressed).onGeometryChange(for: CGRect.self) { $0.frame(in: .named("room")) } action: { new in page.map { placed($0, new) } } }
    }
}
extension View {
    func second() -> some View { foregroundStyle(.secondary) }     // the look of the smaller words; the system's .secondary is too faint on glass over a busy desktop
    func plate(_ page: Model.Page? = nil) -> some View { modifier(Plate(shape: RoundedRectangle(cornerRadius: Look.radius, style: .continuous), page: page)) }
}
/// Glass answers by itself; what lies on a page grows a little fainter under the finger.
struct Press: ButtonStyle {
    @Environment(\.glassy) private var glassy
    @Environment(\.pressing) private var pressing
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle()).opacity(configuration.isPressed && !glassy ? 0.55 : 1).onChange(of: configuration.isPressed) { pressing($1) }
    }
}

// MARK: - the pieces

struct Round: View {
    let symbol: String
    var on = false, tint = Color.accentColor, size: CGFloat = 34
    var body: some View {
        Image(systemName: symbol).font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(on ? Color.white : Color.primary)
            .frame(width: size, height: size).background(Circle().fill(on ? tint : Color.primary.opacity(0.10)))
    }
}
/// The round buttons at the top.
struct Dot: View {
    let symbol: String, label: String
    var page: Model.Page?
    let tap: () -> Void
    var body: some View {
        Button(action: tap) { Image(systemName: symbol).font(.system(size: 20, weight: .medium)).frame(width: 44, height: 44) }.buttonStyle(Press())
            .modifier(Plate(shape: Circle(), fill: Color.primary.opacity(0.10), page: page)).accessibilityLabel(L(label))
    }
}
/// A tile: a tap does it, the arrow at its end opens its page.
struct Wide: View {
    let title: String, line: String, symbol: String
    var on = false, tint = Color.accentColor, page: Model.Page?
    var more: (() -> Void)?
    let tap: () -> Void
    var body: some View {
        HStack(spacing: 0) {
            Button(action: tap) {
                HStack(spacing: 8) {
                    Round(symbol: symbol, on: on, tint: tint)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L(title)).font(Look.title).lineLimit(1).minimumScaleFactor(0.85)
                        Text(L(line)).font(Look.line).second().lineLimit(2).minimumScaleFactor(0.85).multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                }.padding(.leading, 8).frame(maxHeight: .infinity)
            }.buttonStyle(Press()).accessibilityLabel("\(L(title)), \(L(line))").accessibilityAddTraits(on ? .isSelected : [])
            if let more {
                Button(action: more) {
                    Image(systemName: "chevron.right").font(.system(size: 17, weight: .bold)).second().frame(width: 44).frame(maxHeight: .infinity)
                }.buttonStyle(Press()).accessibilityLabel(L("Settings") + ": " + L(title))
            } else { Color.clear.frame(width: 10) }
        }.frame(height: Look.tile).plate(page)
    }
}
struct Half: View {
    let title: String, symbol: String, tap: () -> Void
    var body: some View {
        Button(action: tap) {
            VStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 25, weight: .medium))
                Text(L(title)).font(.system(size: 13, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.85)
            }.frame(maxWidth: .infinity).frame(height: Look.tile)
        }.buttonStyle(Press()).plate()
    }
}
/// The system's switch; the whole row is there for the finger.
struct Switch: View {
    let title: String, on: Bool, tap: (Bool) -> Void
    var body: some View {
        HStack {
            Text(L(title)).font(.system(size: 15)).multilineTextAlignment(.leading)
            Spacer(minLength: 12)
            Knob(on: on, tap: tap)
        }.padding(.horizontal, 16).frame(minHeight: Look.row).contentShape(Rectangle()).onTapGesture { tap(!on) }
            .accessibilityRepresentation { Toggle(L(title), isOn: Binding { on } set: { tap($0) }) }
    }
}
struct Knob: View {
    let on: Bool, tap: (Bool) -> Void
    var body: some View { Toggle("", isOn: Binding { on } set: { tap($0) }).toggleStyle(.switch).labelsHidden().controlSize(.large).tint(.green) }
}
/// One plugin in the list: what it is and how it is; a tap opens its page, the switch switches it.
struct PluginRow: View {
    let plugin: AddOn, open: () -> Void, tap: (Bool) -> Void
    private var words: String {
        if !plugin.on || !plugin.running || plugin.permissions.isEmpty { return plugin.state }
        if !plugin.missing.isEmpty { return "Not allowed: " + plugin.missing.joined(separator: ", ") }
        return plugin.state + (plugin.permissions.allSatisfy { $0.given == true } ? ", has its permissions" : ", permissions not known")
    }
    var body: some View {
        let wrong = plugin.on && (!plugin.running || !plugin.missing.isEmpty)
        HStack(spacing: 0) {
            Button(action: open) {
                HStack(spacing: 13) {
                    Round(symbol: plugin.symbol, on: plugin.on)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(plugin.title).font(Look.title).lineLimit(1)
                        Text(plugin.line).font(Look.line).second().lineLimit(3).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Label(words, systemImage: wrong ? "exclamationmark.triangle.fill" : plugin.on ? "checkmark.circle.fill" : "circle").font(Look.line.weight(.semibold)).padding(.top, 2)
                    }
                    Spacer(minLength: 8)
                }.padding(.leading, 14).padding(.vertical, 14)
            }.buttonStyle(Press()).accessibilityLabel("\(plugin.title), \(plugin.state), \(plugin.line)")
            Knob(on: plugin.on, tap: tap).padding(.horizontal, 6).frame(maxHeight: .infinity).contentShape(Rectangle()).onTapGesture { tap(!plugin.on) }.accessibilityLabel("\(plugin.title) on")
            Button(action: open) { Image(systemName: "chevron.right").font(.system(size: 17, weight: .bold)).second().frame(width: 44).frame(maxHeight: .infinity) }.buttonStyle(Press()).accessibilityLabel("Settings of \(plugin.title)")
        }.fixedSize(horizontal: false, vertical: true)
    }
}
struct PermissionRow: View {
    let permission: AddOn.Permission, tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 10) {
                Text(permission.name).font(.system(size: 17))
                Spacer(minLength: 12)
                Text(permission.given == true ? "Allowed" : permission.given == false ? "Not allowed. Tap to allow it" : "Not known. Tap to look").font(Look.line).second()
                Image(systemName: permission.given == true ? "checkmark.circle.fill" : permission.given == false ? "exclamationmark.triangle.fill" : "questionmark.circle").font(.system(size: 17))
            }.padding(.horizontal, 16).frame(minHeight: Look.row)
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}
/// Asks once more, for a few seconds.
struct RemoveButton: View {
    let tap: () -> Void
    @TCState private var sure = false
    var body: some View {
        Big(title: sure ? "Tap again to remove it" : "Remove", symbol: "trash") {
            if sure { sure = false; tap() } else { sure = true; DispatchQueue.main.asyncAfter(deadline: .now() + 4) { sure = false } }
        }
    }
}
struct Choice: View {
    let names: [String], chosen: Int?, tap: (Int) -> Void
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, name in
                Button { tap(i) } label: {
                    Text(L(name)).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(i == chosen ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity).frame(height: 50).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(i == chosen ? Color.accentColor : Look.fill))
                }.buttonStyle(Press()).accessibilityAddTraits(i == chosen ? .isSelected : [])
            }
        }
    }
}
/// A number: the system's slider. It is written when the finger lets go.
struct Steps: View {
    let setting: AddOn.Setting, value: Double, tap: (Double) -> Void
    @TCState private var moving: Double?
    var body: some View {
        HStack(spacing: 14) {
            Text(setting.title).font(.system(size: 17))
            Spacer(minLength: 12)
            Slider(value: Binding { moving ?? value } set: { moving = ($0 * 100).rounded() / 100 }, in: setting.least...setting.most) { began in if !began, let now = moving { tap(now); moving = nil } }
                .controlSize(.extraLarge).labelsHidden().frame(minWidth: 80, idealWidth: 138, maxWidth: 170).accessibilityLabel(setting.title)
            Text(String(format: "%.1f", moving ?? value)).font(.system(size: 18, weight: .semibold).monospacedDigit()).frame(width: 38, alignment: .trailing)
        }.padding(.horizontal, 16).frame(minHeight: Look.row)
    }
}
struct Group2<Content: View>: View {            // rows on one ground
    @ViewBuilder let content: Content
    var body: some View { VStack(spacing: 0) { content }.background(RoundedRectangle(cornerRadius: Look.radius, style: .continuous).fill(Look.fill)) }
}
struct Hint: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(L(text)).font(Look.line).second().fixedSize(horizontal: false, vertical: true).padding(.horizontal, 6).frame(maxWidth: .infinity, alignment: .leading) }
}
struct Big: View {
    let title: String, symbol: String
    var strong = false
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Label(L(title), systemImage: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(strong ? Color.white : Color.primary).frame(maxWidth: .infinity).frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(strong ? Color.accentColor : Look.fill))
        }.buttonStyle(Press())
    }
}

// MARK: - the pages

// Independent subscription; no timer, no extra sensor calls.
struct TopLine: View {
    @ObservedObject var status: Status
    let more: () -> Void, close: () -> Void
    private func value(_ n: Int?, suffix: String) -> String { n.map { "\($0)"+suffix } ?? "N/A" }
    private func temp(_ value: Int?, _ count: Int, _ all: Int) -> String {
        guard let value else { return "N/A" }
        return "\(value)°C" + (count < all ? "*" : "")
    }
    private func metric(_ name: String, _ value: String, hint: String = "") -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(L(name)).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.85)
            Text(value).font(.system(size: 16, weight: .semibold, design: .rounded).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.75)
        }.frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 36)
          .accessibilityElement(children: .ignore).accessibilityLabel(Text(L(name))).accessibilityValue(Text(value)).accessibilityHint(Text(L(hint)))
    }
    private func thermal(_ name: String, _ n: Int?, _ count: Int, _ all: Int) -> some View {
        metric(name,temp(n,count,all),hint:n != nil && count < all ? "Partial sensor coverage" : n == nil ? "Not available" : "")
    }
    var body: some View {
        let n = status.now, m = n.metrics
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(L("Tablet Controls")).font(.system(size: 20, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Dot(symbol: "ellipsis", label: "More", page: .more, tap: more)
                Dot(symbol: "xmark", label: "Close", tap: close)
            }.frame(minHeight: 44)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    metric("Battery",value(n.percent,suffix:"%"))
                    metric("Power",n.watts.map { String(format:"%.1f W",$0) } ?? "N/A")
                    metric("CPU load",value(m.cpuUse,suffix:"%"))
                }
                Divider()
                HStack(spacing: 8) {
                    thermal("SoC temp",m.soc,m.socCount,44)
                    thermal("CPU temp",m.cpu,m.cpuCount,15)
                    thermal("GPU temp",m.gpu,m.gpuCount,8)
                }
                Divider()
                HStack(spacing: 8) {
                    metric("Battery temp",value(n.degrees,suffix:"°C"))
                    metric("UFS commands",value(m.ufsCommands,suffix:zh(" cmd/s"," 次/秒")),hint:"Commands per second, not throughput")
                    VStack(alignment: .leading,spacing: 3) {
                        Text(L("GPU load")+": N/A").font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                        Text(L("UFS temp")+": N/A").font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                }
                if (m.soc != nil && m.socCount < 44) || (m.cpu != nil && m.cpuCount < 15) || (m.gpu != nil && m.gpuCount < 8) {
                    Text("* "+L("Partial sensor coverage")).font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }.padding(10).background(RoundedRectangle(cornerRadius: Look.radius).fill(Look.fill))
        }
    }
}
struct Trouble: View {
    let text: String
    @Environment(\.glassy) private var glassy
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
            Text(text).foregroundStyle(glassy ? Color.primary : .red)
        }.font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, glassy ? 18 : 6).padding(.vertical, glassy ? 14 : 0)
            .modifier(Plate(shape: RoundedRectangle(cornerRadius: Look.radius, style: .continuous), fill: .clear, touch: false)).accessibilityElement(children: .combine)
    }
}
struct Card: View {
    let model: Model, page: Model.Page, now: Reading
    var body: some View {
        VStack(spacing: Look.gap) {
            switch page {
            case .tiles:
                TopLine(status: model.status, more: { model.page = .more }, close: { model.wish(.close) })
                ForEach(Array(tileGroups(now).enumerated()), id: \.offset) { _, group in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L(group.title)).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
                        ForEach(rows(group.tiles), id: \.self) { row in HStack(spacing: Look.gap) { ForEach(row, id: \.self) { tile($0) } } }
                    }
                }
            case .keyboard: header("Keyboard"); keyboard
            case .pin: header("PIN"); pin
            case .charge: header("Charging"); charge
            case .rays: header("Ray tracing"); rays
            case .plugins: header("Plugins"); plugins
            case .addon(let id): header(now.addons.first { $0.id == id }?.title ?? "", back: .plugins); addon(id)
            case .more: header("More"); more
            }
            if !now.note.isEmpty { Trouble(text: now.note) }
        }.padding(12)
    }

    private func header(_ title: String, back: Model.Page = .tiles) -> some View {
        HStack(spacing: 12) {
            Dot(symbol: "chevron.left", label: "Back") { model.page = back }
            Text(L(title)).font(.system(size: 20, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            Spacer()
            Dot(symbol: "xmark", label: "Close") { model.wish(.close) }
        }.padding(.horizontal, 2).frame(height: 44)
    }

    @ViewBuilder private func tile(_ tile: Tile) -> some View {
        switch tile {
        case .rotation:
            let locked = now.rotation?.locked == true
            Wide(title: "Rotation", line: locked ? "Locked" : "Turns with the tablet", symbol: locked ? "lock.rotation" : "lock.rotation.open", on: locked, tint: Look.red) { model.wish(.rotationLock(!locked)) }
        case .turn:
            HStack(spacing: Look.gap) {
                Half(title: "Turn left", symbol: "rotate.left") { model.wish(.turn(270)) }
                Half(title: "Turn right", symbol: "rotate.right") { model.wish(.turn(90)) }
            }
        case .keyboard:
            let k = now.keyboard ?? .init()
            Wide(title: "Keyboard", line: !k.running ? "Off. Tap to start it" : k.shown ? "Tap to hide it" : "Tap to show it", symbol: "keyboard", on: k.shown, page: .keyboard,
                 more: { model.page = .keyboard }) { model.wish(!k.running ? .keyboardRunning(true) : .keyboardShown(!k.shown)) }
        case .automatic:
            let k = now.keyboard ?? .init()
            Wide(title: "Automatic", line: k.automatic ? "Keyboard comes in text fields" : "Keyboard only by hand", symbol: "hand.tap", on: k.automatic && k.running) {
                if k.running { model.wish(.keyboardSet(.automatic(!k.automatic))) } }
        case .charge:
            let c = now.charge?.state
            Wide(title: "Charging", line: chargeWords(c), symbol: c?.resting == true ? "powerplug.fill" : "powerplug", on: c.map { $0.limit > 0 || $0.passthrough } ?? false, tint: Look.green, page: .charge,
                 more: { model.page = .charge }) { model.page = .charge }
        case .full:
            let left = now.full ?? 0
            Wide(title: "Full speed", line: left > 0 ? zh("Still "+clock(left),"剩余 "+clock(left)) : now.curve == 0 ? "Always on" : "Tap for two minutes", symbol: "speedometer", on: left > 0, tint: Look.orange) {
                model.wish(.full(left > 0 ? 0 : 120)) }
        case .lock:
            let on = now.pin?.on == true
            Wide(title: on ? "Lock now" : "PIN", line: on ? "Opens with your PIN" : now.pin?.rescued == true ? "Was switched off for safety" : "Off. Tap to set one", symbol: "lock.fill", page: .pin, more: { model.page = .pin }) {
                model.wish(on ? .lockNow : .pinWindow) }
        case .cover:
            let on = now.cover == true
            Wide(title: "Cover", line: on ? "Sleeps when closed" : "Off", symbol: on ? "book.closed.fill" : "book.closed", on: on) { model.wish(.cover(!on)) }
        case .rays:
            let count = now.rays?.apps.filter(\.on).count ?? 0
            Wide(title: "Ray tracing", line: count == 0 ? "Off" : count == 1 ? "On for one app" : zh("On for \(count) apps","\(count) 个应用已开启"), symbol: "rays", on: count > 0, tint: Look.purple, page: .rays, more: { model.page = .rays }) { model.page = .rays }
        case .plugins: Wide(title: "Plugins", line: now.addons.contains(where: { $0.on && (!$0.running || !$0.missing.isEmpty) }) ? pluginsLine(now.addons) : zh(pluginsLine(now.addons),"\(now.addons.filter(\.on).count)/\(now.addons.count) 已开启"), symbol: "puzzlepiece.extension", page: .plugins, more: { model.page = .plugins }) { model.page = .plugins }
        case .addon(let id):
            if let a = now.addons.first(where: { $0.id == id }) {
                Wide(title: a.title, line: a.state, symbol: a.symbol, on: a.on, page: .addon(id), more: { model.page = .addon(id) }) { model.wish(.addon(id, on: !a.on)) }
            }
        }
    }

    @ViewBuilder private var keyboard: some View {
        if let k = now.keyboard {
            if k.running {
                Choice(names: ["Docked", "Floating", "Split"], chosen: k.mode) { model.wish(.keyboardSet(.mode($0))) }
                Choice(names: ["Comfortable", "Pro, with arrow keys"], chosen: k.layout) { model.wish(.keyboardSet(.layout($0))) }
                Group2 {
                    Switch(title: "Show it when a text field is tapped", on: k.automatic) { model.wish(.keyboardSet(.automatic($0))) }
                    Switch(title: "Stay away while a keyboard is connected", on: k.stayAway) { model.wish(.keyboardSet(.stayAway($0))) }
                    Switch(title: "Handle at the edge of the screen", on: k.handle) { model.wish(.keyboardSet(.handle($0))) }
                    Switch(title: "Word suggestions", on: k.words) { model.wish(.keyboardSet(.words($0))) }
                    Switch(title: "Key clicks", on: k.clicks) { model.wish(.keyboardSet(.clicks($0))) }
                }
                HStack(spacing: Look.gap) {
                    Big(title: "Quit until the next login", symbol: "power") { model.wish(.keyboardRunning(false)) }
                    Big(title: "Restart", symbol: "arrow.clockwise") { model.wish(.keyboardRestart) }
                }
                Big(title: "It types nothing? Allow it…", symbol: "hand.raised") { model.wish(.keyboardAllow) }
            } else {
                Big(title: "Start the keyboard", symbol: "power", strong: true) { model.wish(.keyboardRunning(true)) }
            }
        }
    }
    @ViewBuilder private var pin: some View {
        if let p = now.pin {
            if p.on {
                Big(title: "Lock now", symbol: "lock.fill", strong: true) { model.wish(.lockNow) }
                Group2 { Switch(title: "Ask for the PIN after sleep", on: p.lockOnSleep) { model.wish(.lockOnSleep($0)) } }
            }
            Big(title: p.on ? "Change the PIN…" : "Set a PIN…", symbol: "key.fill", strong: !p.on) { model.wish(.pinWindow) }
            Hint("Your password always works on the lock screen too.")
        }
    }
    @ViewBuilder private var charge: some View {
        if let c = now.charge {
            Text(c.trouble.isEmpty ? c.state.line : zh("Not switched: ","未切换：") + c.trouble).font(Look.title).foregroundStyle(c.trouble.isEmpty ? Color.primary : .red).padding(.horizontal, 6).frame(maxWidth: .infinity, alignment: .leading)
            let limits = Set([0, 80, 90, c.state.own]).sorted()
            Choice(names: limits.map { $0 == 0 ? "No limit" : zh("Stop at \($0)%","限充 \($0)%") }, chosen: limits.firstIndex(of: c.state.own)) { model.wish(.limit(limits[$0])) }
            if c.state.system > 0 { Hint("System Settings has a limit too: \(c.state.system) %. The lower one counts.") }
            Group2 { Switch(title: "Passthrough", on: c.state.passthrough) { model.wish(.passthrough($0)) } }
            Hint("Passthrough: the battery rests and the charger feeds the tablet. It begins above 20 %.")
        }
    }
    @ViewBuilder private var rays: some View {
        if let r = now.rays {
            Hint("Better light and shadows in games that can do it. It is slower. A change counts when the app is started again.")
            if r.apps.isEmpty { Hint("No other apps found.") }
            Group2 { ForEach(r.apps) { app in Switch(title: app.name, on: app.on) { model.wish(.rays(app.id, $0)) } } }
        }
    }
    @ViewBuilder private var plugins: some View {
        if now.addons.isEmpty { Hint("No plugins are installed. A plugin comes as a package of its own and is installed by its own script.") } else {
            Group2 { ForEach(now.addons) { a in PluginRow(plugin: a, open: { model.page = .addon(a.id) }) { model.wish(.addon(a.id, on: $0)) } } }
            Hint("Each is a program of its own. Switched off, it does not run and does not start at login.")
        }
    }
    @ViewBuilder private func addon(_ id: String) -> some View {
        if let a = now.addons.first(where: { $0.id == id }) {
            Hint(a.line)
            Group2 {
                Switch(title: "On", on: a.on) { model.wish(.addon(id, on: $0)) }
                Switch(title: "Show as a tile on the main page", on: a.tile) { model.wish(.addonTile(id, $0)) }
            }
            if a.on, !a.running { Hint("Its program does not run.") }
            if !a.permissions.isEmpty { Group2 { ForEach(a.permissions, id: \.name) { p in PermissionRow(permission: p) { model.wish(.addonAllow(p.name)) } } } }
            if !a.settings.isEmpty { Group2 {
                ForEach(a.settings, id: \.key) { s in
                    switch s.value {
                    case .yes(let on): Switch(title: s.title, on: on) { model.wish(.addonSet(id, key: s.key, .yes($0))) }
                    case .number(let n): Steps(setting: s, value: n) { model.wish(.addonSet(id, key: s.key, .number($0))) }
                    }
                }
            } }
            RemoveButton { model.wish(.addonRemove(id)); model.page = .plugins }
        }
    }
    @ViewBuilder private var more: some View {
        Hint("Handle at the right edge that opens this panel. When needed: in full screen, and upright, where the menu bar has no room for the icon.")
        Choice(names: ["When needed", "Always", "Never"], chosen: now.handle.rawValue) { model.wish(.handle(HandleMode(rawValue: $0) ?? .automatic)) }
        Hint("Opening the app Tablet Controls shows this panel too.")
        Big(title: now.addons.isEmpty ? "Plugins" : "Plugins (\(now.addons.count))", symbol: "puzzlepiece.extension") { model.page = .plugins }
        if let curve = now.curve { Hint(curve == 0 ? "Graphics: always at full speed." : "Graphics: slower at rest to save power, at full speed when there is work.") }
        if let ac=now.acSleep {
            Group2 { Switch(title: "Keep awake on AC with display off", on:now.acStandbyEnabled) { model.wish(.acSleep($0)) } }
            if !ac.trouble.isEmpty { Hint(ac.trouble) }
            if ac.enabled && !ac.restorable { Hint("The existing AC timeout has no saved prior value; turning off this switch releases only our hold.") }
            Hint("Only while plugged in and the display is actually off. Waking the display releases the hold; manual sleep remains available when awake. Battery and display settings are untouched.")
        } else { Hint("AC power plan not available.") }
        Hint("Temperatures are maximum valid hardware sensors, not skin temperature. * Partial sensor coverage. UFS cmd/s counts driver commands, not throughput or utilization. UFS temperature and GPU utilization are unavailable until verified.")
        Hint(now.version)
    }
}

/// One page in the room for the card, at its top; it scrolls when it is higher. Deck puts it on the screen.
struct Leaf: View {
    enum Ground { case tiles, sheet, solid(AnyView) }       // tiles: each its own glass; sheet: on the one glass Deck lays under it; solid: on that plate
    let model: Model
    @ObservedObject var face: Face
    let ground: Ground
    var placed: (Model.Page, CGRect) -> Void = { _, _ in }, high: (CGFloat) -> Void = { _ in }
    var body: some View {
        ZStack(alignment: .top) {
            if case .sheet = ground {} else { Color.clear.contentShape(Rectangle()).onTapGesture { model.wish(.close) } }       // below the card
            grounded.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high($0) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).coordinateSpace(.named("room"))
    }
    private var sheet: RoundedRectangle { RoundedRectangle(cornerRadius: Look.sheet, style: .continuous) }
    @ViewBuilder private var grounded: some View {
        switch ground {
        case .tiles: GlassEffectContainer(spacing: Look.merge) { fitting.environment(\.glassy, true).environment(\.placed, placed) }.contentShape(sheet).onTapGesture {}       // all tiles' glass drawn in one go
        case .sheet: fitting
        case .solid(let plate): fitting.background(plate).clipShape(sheet).overlay(sheet.strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)).contentShape(sheet).onTapGesture {}
        }
    }
    private var fitting: some View {
        ViewThatFits(in: .vertical) {
            Card(model: model, page: face.page, now: face.now)
            ScrollView(.vertical) { Card(model: model, page: face.page, now: face.now) }
        }
    }
}
