import SwiftUI

// MARK: - 配色（与 App 图标一致：蓝色主调 + 绿色确认）

enum Palette {
    static let accent  = Color(red: 0.15, green: 0.39, blue: 0.92)
    static let accent2 = Color(red: 0.35, green: 0.62, blue: 1.00)
    static let green   = Color(red: 0.18, green: 0.78, blue: 0.45)
    static let orange  = Color(red: 0.98, green: 0.60, blue: 0.22)
    static let rose    = Color(red: 0.96, green: 0.36, blue: 0.42)
    static let ink     = Color(red: 0.09, green: 0.11, blue: 0.17)
    static let inkSoft = Color(red: 0.38, green: 0.42, blue: 0.51)
}

// MARK: - 背景：光斑是玻璃可读性的前提
// Liquid Glass 靠折射背景成像，纯色底会显得灰白呆板。
// 这里放几团柔光，玻璃才有东西可"折"。

struct AuroraBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.97, green: 0.98, blue: 1.00),
                    Color(red: 0.93, green: 0.95, blue: 1.00),
                    Color(red: 0.96, green: 0.97, blue: 0.99)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Palette.accent.opacity(0.55))
                .frame(width: 340, height: 340)
                .blur(radius: 110)
                .offset(x: -130, y: -300)

            Circle()
                .fill(Palette.accent2.opacity(0.45))
                .frame(width: 300, height: 300)
                .blur(radius: 100)
                .offset(x: 150, y: -120)

            Circle()
                .fill(Palette.green.opacity(0.35))
                .frame(width: 320, height: 320)
                .blur(radius: 120)
                .offset(x: 120, y: 260)

            Circle()
                .fill(Palette.orange.opacity(0.22))
                .frame(width: 260, height: 260)
                .blur(radius: 110)
                .offset(x: -150, y: 180)
        }
        .ignoresSafeArea()
    }
}

// MARK: - 玻璃容器

extension View {
    /// 标准玻璃卡片。注意 glassEffect 必须放在 padding / frame 之后，
    /// 否则玻璃只会包住内容本身的大小。
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 24, tint: Color? = nil) -> some View {
        if let tint {
            self.glassEffect(.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
        } else {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        }
    }

    /// 小号玻璃块（标签、徽章）
    @ViewBuilder
    func glassChip(tint: Color? = nil) -> some View {
        if let tint {
            self.padding(.horizontal, 12).padding(.vertical, 7)
                .glassEffect(.regular.tint(tint), in: .capsule)
        } else {
            self.padding(.horizontal, 12).padding(.vertical, 7)
                .glassEffect(.regular, in: .capsule)
        }
    }
}

// MARK: - 通用页头

struct PageHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.ink)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.inkSoft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 月份调节器
//
// 放在页头标题右边：‹ 2026年12月 ›
// 点中间的月份回到当月 —— 翻远了不用一格格点回来。

struct MonthStepper: View {
    @Binding var month: Date

    private var label: String { Store.monthTitle(month) }

    private var isCurrentMonth: Bool {
        Calendar.current.isDate(month, equalTo: Date(), toGranularity: .month)
    }

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.left") { shift(-1) }

            Button {
                guard !isCurrentMonth else { return }
                withAnimation(.easeOut(duration: 0.18)) { month = Date() }
            } label: {
                Text(label)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(minWidth: 80)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("当前 \(label)，点按回到本月")

            arrow("chevron.right") { shift(1) }
        }
        .padding(.horizontal, 3)
        .padding(.vertical, 3)
        .glassEffect(.regular, in: .capsule)
    }

    private func arrow(_ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Palette.accent)
                .frame(width: 26, height: 26)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private func shift(_ delta: Int) {
        if let m = Calendar.current.date(byAdding: .month, value: delta, to: month) {
            withAnimation(.easeOut(duration: 0.18)) { month = m }
        }
    }
}

// MARK: - 数值格式化

enum Fmt {
    static func days(_ v: Double) -> String {
        if v == 0 { return "0" }
        if v == v.rounded() { return String(Int(v)) }
        return String(format: "%.1f", v)
    }

    /// 把小数工日还原成「25天7小时」这种好读的形式。
    ///
    /// 23.8 工日 其实是 23.777… 四舍五入出来的，直接用小数会让人以为多出来的是零点几小时。
    /// 这里先还原成总小时数（按 0.01 小时消除浮点误差），再按一天 hpd 小时拆成天 + 小时。
    static func duration(days total: Double, hpd: Double) -> String {
        guard total > 0, hpd > 0 else { return "0天" }
        let hours = (total * hpd * 100).rounded() / 100
        var wholeDays = floor(hours / hpd + 1e-9)
        var rest = ((hours - wholeDays * hpd) * 100).rounded() / 100
        if rest >= hpd - 0.005 {
            wholeDays += 1
            rest = 0
        }
        let d = Int(wholeDays)
        if rest < 0.01 {
            return d > 0 ? "\(d)天" : "0天"
        }
        if d == 0 { return "\(trimmed(rest))小时" }
        return "\(d)天\(trimmed(rest))小时"
    }

    private static func trimmed(_ v: Double) -> String {
        if v == v.rounded() { return String(Int(v)) }
        var s = String(format: "%.2f", v)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }

    static func money(_ v: Double) -> String {
        if v == v.rounded() { return String(Int(v)) }
        return String(format: "%.0f", v)
    }
}
