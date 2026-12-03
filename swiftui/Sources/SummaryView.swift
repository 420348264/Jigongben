import SwiftUI

struct SummaryView: View {
    @EnvironmentObject var store: Store

    @State private var month = Date()
    @State private var detailWorker: Worker?

    private var monthName: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f.string(from: month)
    }

    private var grandDays: Double {
        store.data.workers.reduce(0) { $0 + store.totalDays($1.id) }
    }

    private var grandWage: Double {
        store.data.workers.reduce(0) { $0 + (store.totalWage($1) ?? 0) }
    }

    private var hasWage: Bool {
        store.data.workers.contains { ($0.wage ?? 0) > 0 }
    }

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView {
                VStack(spacing: 14) {
                    PageHeader(title: "汇总", subtitle: monthName)
                        .padding(.top, 6)

                    totalsCard

                    GlassEffectContainer(spacing: 10) {
                        VStack(spacing: 10) {
                            ForEach(store.data.workers) { worker in
                                workerRow(worker)
                            }
                        }
                    }

                    Text("点任意一行查看该工人的出勤日历")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.inkSoft)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(item: $detailWorker) { worker in
            CalendarSheet(worker: worker)
                .environmentObject(store)
        }
    }

    // MARK: 合计卡

    private var totalsCard: some View {
        HStack(spacing: 0) {
            statBlock(title: "总工日", value: Fmt.days(grandDays), unit: "工日", tint: Palette.accent)
            Divider().frame(height: 38).opacity(0.35)
            statBlock(title: hasWage ? "总工资" : "出勤人数",
                      value: hasWage ? Fmt.money(grandWage) : String(workingCount),
                      unit: hasWage ? "元" : "人",
                      tint: Palette.green)
        }
        .padding(.vertical, 16)
        .glassCard(cornerRadius: 24)
    }

    private var workingCount: Int {
        store.data.workers.filter { store.totalDays($0.id) > 0 }.count
    }

    private func statBlock(title: String, value: String, unit: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.inkSoft)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                Text(unit)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Palette.inkSoft)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 工人行

    private func workerRow(_ worker: Worker) -> some View {
        let days = store.totalDays(worker.id)
        let wage = store.totalWage(worker)

        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            detailWorker = worker
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Palette.accent.opacity(0.14))
                        .frame(width: 40, height: 40)
                    Text(String(worker.name.prefix(1)))
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Palette.accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(worker.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text(wage != nil ? "日薪 \(Fmt.money(worker.wage ?? 0)) 元" : "未设日薪")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.inkSoft)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Fmt.days(days)) 工日")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(days > 0 ? Palette.accent : Palette.inkSoft)
                    if let wage {
                        Text("\(Fmt.money(wage)) 元")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Palette.green)
                    }
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.inkSoft.opacity(0.6))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(cornerRadius: 20)
    }
}

// MARK: - 出勤日历

struct CalendarSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    let worker: Worker
    @State private var month = Date()

    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    private var monthName: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f.string(from: month)
    }

    private var monthDays: Double {
        guard let m = store.data.entries[worker.id] else { return 0 }
        let prefix = Store.key(month).prefix(7)
        return m.filter { $0.key.hasPrefix(prefix) }
                .values.reduce(0) { $0 + $1.workDays(hpd: store.data.hpd) }
    }

    var body: some View {
        ZStack {
            AuroraBackground()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(worker.name)
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(Palette.ink)
                            Text("本月 \(Fmt.days(monthDays)) 工日")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Palette.inkSoft)
                        }
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Palette.inkSoft)
                                .frame(width: 32, height: 32)
                        }
                        .buttonStyle(.glass)
                    }
                    .padding(.top, 18)

                    monthBar
                    grid
                    legend
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var monthBar: some View {
        HStack {
            Button { shift(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.glass)

            Spacer()
            Text(monthName)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(Palette.ink)
            Spacer()

            Button { shift(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.glass)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .glassCard(cornerRadius: 20)
    }

    private var grid: some View {
        let cells = store.monthGrid(for: month)

        return VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(weekdays, id: \.self) { w in
                    Text(w)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Palette.inkSoft)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7),
                spacing: 6
            ) {
                ForEach(cells.indices, id: \.self) { i in
                    if let date = cells[i] {
                        dayCell(date)
                    } else {
                        Color.clear.frame(height: 54)
                    }
                }
            }
        }
        .padding(12)
        .glassCard(cornerRadius: 24)
    }

    private func dayCell(_ date: Date) -> some View {
        let key = Store.key(date)
        let entry = store.entry(worker.id, key)
        let isToday = Calendar.current.isDateInToday(date)
        let dayNum = Calendar.current.component(.day, from: date)

        return VStack(spacing: 1) {
            Text("\(dayNum)")
                .font(.system(size: 14, weight: entry == nil ? .medium : .semibold, design: .rounded))
                .foregroundStyle(entry == nil ? Palette.inkSoft.opacity(0.55) : Palette.ink)

            if let entry {
                Text(entry.shortLabel(hpd: store.data.hpd))
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(tint(entry))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 54)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(background(entry))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(isToday ? Palette.accent.opacity(0.7) : .clear, lineWidth: 1.5)
        )
    }

    private func tint(_ entry: Entry) -> Color {
        switch entry {
        case .rest: return Palette.orange
        default:    return Palette.green
        }
    }

    private func background(_ entry: Entry?) -> Color {
        guard let entry else { return .clear }
        switch entry {
        case .rest: return Palette.orange.opacity(0.14)
        default:    return Palette.green.opacity(0.14)
        }
    }

    private var legend: some View {
        HStack(spacing: 16) {
            legendItem(color: Palette.green, text: "上班")
            legendItem(color: Palette.orange, text: "休息")
            legendItem(color: Palette.inkSoft.opacity(0.3), text: "未记")
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color.opacity(0.8))
                .frame(width: 9, height: 9)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(Palette.inkSoft)
        }
    }

    private func shift(_ delta: Int) {
        if let m = Calendar.current.date(byAdding: .month, value: delta, to: month) {
            month = m
        }
    }
}
