import SwiftUI
import UIKit

struct SummaryView: View {
    @EnvironmentObject var store: Store

    @State private var month = Date()
    @State private var detailWorker: Worker?
    @State private var exportImage: ExportImage?
    @State private var toast: String?

    // 汇总口径改成一月一算：所有数字都只算当前选中的这个月
    private var grandDays: Double { store.monthUnits(month) }

    /// 当月要展示的工人：在职的全部列出来，已删除的只在「当月有记录」时出现，
    /// 这样一月份删掉不干的人，十二月的汇总里他的工时和工资仍然查得到。
    private var monthWorkers: [Worker] {
        store.data.workers.filter { w in
            !w.isArchived || store.days(w.id, inMonthOf: month) > 0
        }
    }

    private var grandWage: Double {
        monthWorkers.reduce(0) { $0 + (store.wage($1, inMonthOf: month) ?? 0) }
    }

    private var hasWage: Bool {
        monthWorkers.contains { $0.rate > 0 }
    }

    private var workingCount: Int { store.monthWorkingCount(month) }

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView {
                VStack(spacing: 14) {
                    header
                    totalsCard

                    GlassEffectContainer(spacing: 10) {
                        VStack(spacing: 10) {
                            ForEach(monthWorkers) { worker in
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
            .sheet(item: $exportImage) { item in
                ImagePreviewSheet(image: item.image)
            }
        }
        .overlay(alignment: .bottom) { toastBubble }
        .sheet(item: $detailWorker) { worker in
            CalendarSheet(worker: worker, month: month)
                .environmentObject(store)
        }
    }

    // MARK: 页头

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 10) {
                Text("汇总")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.ink)
                    .fixedSize()

                MonthStepper(month: $month)

                Spacer(minLength: 6)

                exportMenu
            }

            Text("共 \(monthWorkers.count) 人 · 当月 \(workingCount) 人出勤")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.inkSoft)
        }
        .padding(.top, 6)
    }

    // MARK: 导出

    private var exportMenu: some View {
        Menu {
            Button {
                // 等菜单收起的动画走完再渲染并弹预览，
                // 否则 sheet 有可能被正在消失的菜单吞掉
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    Task { @MainActor in exportAsImage() }
                }
            } label: {
                Label("导出为图片", systemImage: "photo.on.rectangle")
            }
            Button {
                copySummaryText()
            } label: {
                Label("复制为文字", systemImage: "doc.on.doc")
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 12, weight: .semibold))
                Text("分享")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(Palette.accent)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
        }
    }

    private var exportRows: [ExportRow] {
        monthWorkers.map { w in
            let d = store.days(w.id, inMonthOf: month)
            return ExportRow(id: w.id,
                             name: w.name,
                             days: d,
                             wage: w.rate > 0 ? d * w.rate : nil)
        }
    }

    /// 导出图 / 复制文字里交代口径：一次只汇一个月
    private var rangeText: String { Store.monthTitle(month) }

    @MainActor
    private func exportAsImage() {
        let card = SummaryExportCard(
            rows: exportRows,
            totalDays: grandDays,
            totalWage: hasWage ? grandWage : nil,
            workingCount: workingCount,
            hpd: store.data.hpd,
            generated: Date(),
            rangeText: rangeText
        )

        let renderer = ImageRenderer(content: card)
        renderer.scale = 3              // 1200px 宽，发微信不糊
        renderer.isOpaque = true

        guard let img = renderer.uiImage else {
            flash("生成图片失败，再试一次")
            return
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        exportImage = ExportImage(image: img)
    }

    private func copySummaryText() {
        var lines: [String] = []
        lines.append("【记工汇总】\(rangeText)")
        for r in exportRows {
            var line = "\(r.name)  \(Fmt.duration(days: r.days, hpd: store.data.hpd))"
            if let w = r.wage { line += "  \(Fmt.money(w)) 元" }
            lines.append(line)
        }
        var totalLine = "合计  \(Fmt.duration(days: grandDays, hpd: store.data.hpd))"
        if hasWage { totalLine += "  \(Fmt.money(grandWage)) 元" }
        lines.append(totalLine)
        lines.append("（一天按 \(Fmt.days(store.data.hpd)) 小时折算）")

        UIPasteboard.general.string = lines.joined(separator: "\n")
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        flash("已复制，可直接粘贴到微信")
    }

    @ViewBuilder
    private var toastBubble: some View {
        if let toast {
            Text(toast)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .glassCard(cornerRadius: 14)
                .padding(.bottom, 100)
                .transition(.opacity)
        }
    }

    private func flash(_ msg: String) {
        withAnimation { toast = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
            withAnimation { toast = nil }
        }
    }

    // MARK: 合计卡

    private var totalsCard: some View {
        HStack(spacing: 0) {
            statBlock(title: "当月工时",
                      value: Fmt.duration(days: grandDays, hpd: store.data.hpd),
                      unit: "",
                      tint: Palette.accent)
            Divider().frame(height: 38).opacity(0.35)
            statBlock(title: hasWage ? "当月工资" : "出勤人数",
                      value: hasWage ? Fmt.money(grandWage) : String(workingCount),
                      unit: hasWage ? "元" : "人",
                      tint: Palette.green)
        }
        .padding(.vertical, 16)
        .glassCard(cornerRadius: 24)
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
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Palette.inkSoft)
                }
            }
            .padding(.horizontal, 6)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 工人行

    private func workerRow(_ worker: Worker) -> some View {
        let days = store.days(worker.id, inMonthOf: month)
        let wage = store.wage(worker, inMonthOf: month)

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
                    Text(wage != nil ? "日薪 \(Fmt.money(worker.rate)) 元" : "未设日薪")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.inkSoft)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(Fmt.duration(days: days, hpd: store.data.hpd))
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
    @State private var month: Date
    @State private var detail: DayDetail?

    init(worker: Worker, month: Date = Date()) {
        self.worker = worker
        _month = State(initialValue: month)
    }

    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    private var monthName: String { Store.monthTitle(month) }

    private var monthDays: Double {
        store.days(worker.id, inMonthOf: month)
    }

    /// 该月写过备注的日期（倒序）
    private var noteDays: [String] {
        store.monthNoteDays(worker.id, inMonthOf: month)
    }

    private var subtitle: String {
        var s = "本月 \(Fmt.duration(days: monthDays, hpd: store.data.hpd))"
        if !noteDays.isEmpty { s += " · 备注 \(noteDays.count) 天" }
        return s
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
                            Text(subtitle)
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
                    noteList
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(item: $detail) { item in
            DayDetailSheet(worker: worker, day: item.day)
                .environmentObject(store)
        }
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
        let note = store.note(worker.id, key)
        let isToday = Calendar.current.isDateInToday(date)
        let dayNum = Calendar.current.component(.day, from: date)

        return Button {
            detail = DayDetail(id: key, day: key)
        } label: {
            VStack(spacing: 1) {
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
            // 有备注的格子右上角点一个小蓝点，点开格子能看全文
            .overlay(alignment: .topTrailing) {
                if note != nil {
                    Circle()
                        .fill(Palette.accent)
                        .frame(width: 6, height: 6)
                        .padding(5)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText(dayNum: dayNum, entry: entry, note: note))
    }

    private func accessibilityText(dayNum: Int, entry: Entry?, note: String?) -> String {
        var s = "\(dayNum)日"
        if let entry { s += "，" + entry.shortLabel(hpd: store.data.hpd) }
        if let note { s += "，备注：" + note }
        return s
    }

    private func tint(_ entry: Entry) -> Color {
        switch entry {
        case .rest: return Palette.orange
        case .full: return Palette.green
        case .half, .hours: return Palette.accent
        }
    }

    private func background(_ entry: Entry?) -> Color {
        guard let entry else { return .clear }
        switch entry {
        case .rest: return Palette.orange.opacity(0.14)
        case .full: return Palette.green.opacity(0.14)
        case .half, .hours: return Palette.accent.opacity(0.14)
        }
    }

    private var legend: some View {
        HStack(spacing: 9) {
            legendItem(color: Palette.green, text: "一天")
            legendItem(color: Palette.accent, text: "非全天")
            legendItem(color: Palette.orange, text: "休息")
            legendItem(color: Palette.inkSoft.opacity(0.3), text: "未记")
            legendItem(color: Palette.accent, text: "有备注", round: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
    }

    private func legendItem(color: Color, text: String, round: Bool = false) -> some View {
        HStack(spacing: 5) {
            Group {
                if round {
                    Circle().fill(color.opacity(0.9)).frame(width: 6, height: 6)
                } else {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(color.opacity(0.8))
                        .frame(width: 9, height: 9)
                }
            }
            Text(text)
                .font(.system(size: 10.5))
                .foregroundStyle(Palette.inkSoft)
                .lineLimit(1)
        }
    }

    // MARK: 本月备注列表（把备注文字直接摊开，不用逐格点）

    @ViewBuilder
    private var noteList: some View {
        if !noteDays.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("本月备注")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Spacer()
                    Text("\(noteDays.count) 天")
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.inkSoft)
                }

                ForEach(noteDays, id: \.self) { day in
                    if let note = store.note(worker.id, day) {
                        Button {
                            detail = DayDetail(id: day, day: day)
                        } label: {
                            HStack(alignment: .top, spacing: 8) {
                                Text(shortDay(day))
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Palette.accent)
                                    .frame(width: 46, alignment: .leading)
                                Text(note)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Palette.ink.opacity(0.86))
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
            .glassCard(cornerRadius: 20)
        }
    }

    /// "2026-12-23" → "12/23"（日历详情是整月，月份写出来更明确）
    private func shortDay(_ key: String) -> String {
        let parts = key.split(separator: "-")
        guard parts.count == 3 else { return key }
        let m = Int(parts[1]) ?? 0
        let d = Int(parts[2]) ?? 0
        return "\(m)/\(d)"
    }

    private func shift(_ delta: Int) {
        if let m = Calendar.current.date(byAdding: .month, value: delta, to: month) {
            month = m
        }
    }
}

// MARK: - 日历当日详情（打工时 + 备注）

struct DayDetail: Identifiable {
    let id: String
    let day: String
}

struct DayDetailSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    let worker: Worker
    let day: String

    private var dateTitle: String {
        guard let d = Store.dayFormatter.date(from: day) else { return day }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: d)
    }

    private var entry: Entry? { store.entry(worker.id, day) }
    private var note: String? { store.note(worker.id, day) }

    private var entryText: String {
        guard let entry else { return "未记工时" }
        return entry.shortLabel(hpd: store.data.hpd)
    }

    private var entryTint: Color {
        guard let entry else { return Palette.inkSoft }
        switch entry {
        case .rest: return Palette.orange
        case .full: return Palette.green
        case .half, .hours: return Palette.accent
        }
    }

    var body: some View {
        ZStack {
            AuroraBackground()

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(dateTitle)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(Palette.ink)
                        HStack(spacing: 6) {
                            Text(worker.name)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Palette.inkSoft)
                            Text(entryText)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(entryTint)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(entryTint.opacity(0.13)))
                        }
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Palette.inkSoft)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.glass)
                }
                .padding(.top, 16)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 5) {
                        Image(systemName: "text.alignleft")
                            .font(.system(size: 10, weight: .semibold))
                        Text("备注")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(Palette.accent.opacity(0.9))

                    if let note {
                        ScrollView {
                            Text(note)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Palette.ink.opacity(0.88))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxHeight: 130)
                    } else {
                        Text("这天没有写备注")
                            .font(.system(size: 14))
                            .foregroundStyle(Palette.inkSoft.opacity(0.75))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white.opacity(0.5))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.05), lineWidth: 1)
                )

                Text("备注在「记工」页解锁后修改")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.inkSoft.opacity(0.85))
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 10)
        }
        .presentationDetents([.height(320)])
        .presentationDragIndicator(.visible)
    }
}
