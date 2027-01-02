import SwiftUI
import UIKit

/// 记工页：每个工人一张卡片，卡片里直接放四个胶囊按钮（半天 / 一天 / 休息 / 自定义）。
/// 点一下即记录，不再整行弹二级菜单 —— 与 Obj-C 版的操作路径保持一致。
struct EntryView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var scenePhase

    @State private var cursor = Date()
    @State private var idleTimer: Timer?
    @State private var toast: String?
    @State private var hoursTarget: Worker?
    @State private var hoursText = ""
    @State private var noteTarget: Worker?
    @State private var showDayPicker = false
    @State private var pickerMonth = Date()

    private var dayKey: String { Store.key(cursor) }
    private var unlocked: Bool { store.unlockedDays.contains(dayKey) }

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView {
                VStack(spacing: 11) {
                    HStack(alignment: .top) {
                        PageHeader(title: "记工",
                                   subtitle: "默认一天 \(Fmt.days(store.data.hpd)) 小时")
                        Spacer(minLength: 8)
                        lockButton
                    }
                    .padding(.top, 6)

                    dateBar

                    if showDayPicker {
                        DayPickerPanel(month: $pickerMonth, selected: cursor) { d in
                            pickDay(d)
                        }
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.94, anchor: .top).combined(with: .opacity),
                            removal: .scale(scale: 0.94, anchor: .top).combined(with: .opacity)
                        ))
                    }

                    GlassEffectContainer(spacing: 10) {
                        VStack(spacing: 10) {
                            ForEach(store.activeWorkers) { w in
                                workerCard(w)
                            }
                        }
                    }

                    Text(unlocked ? "已解锁 · 90 秒无操作会自动锁定"
                                  : "已锁定 · 点右上角解锁后才能修改")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.inkSoft)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 150)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 0) {
                Spacer()
                bottomBar
            }
        }
        .overlay(alignment: .bottom) { toastBubble }
        .alert("记几小时", isPresented: hoursAlert) {
            TextField("小时数", text: $hoursText)
            Button("取消", role: .cancel) { hoursTarget = nil }
            Button("确定") { commitHours() }
        } message: {
            Text("\(hoursTarget?.name ?? "") · 一天按 \(Fmt.days(store.data.hpd)) 小时折算")
        }
        .sheet(item: $noteTarget) { w in
            NoteEditorSheet(worker: w, day: dayKey) { msg in
                if !msg.isEmpty { flash(msg) }
            }
            .environmentObject(store)
        }
        .onChange(of: dayKey) { _, _ in
            store.unlockedDays.removeAll()
            stopIdleTimer()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                store.unlockedDays.removeAll()
                stopIdleTimer()
            }
        }
        .onDisappear {
            // 离开记工页（切到其他 Tab）即上锁
            showDayPicker = false
            store.unlockedDays.removeAll()
            stopIdleTimer()
        }
    }

    private var hoursAlert: Binding<Bool> {
        Binding(get: { hoursTarget != nil },
                set: { if !$0 { hoursTarget = nil } })
    }

    // MARK: 日期条

    private var dateBar: some View {
        HStack(spacing: 12) {
            Button { shift(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.glass)

            Spacer()

            // 日期整块可点：面板紧贴日期条下方展开，手指不用离开原来的位置
            Button {
                if showDayPicker {
                    withAnimation(.snappy(duration: 0.24)) { showDayPicker = false }
                } else {
                    pickerMonth = cursor
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                        showDayPicker = true
                    }
                }
            } label: {
                VStack(spacing: 1) {
                    HStack(spacing: 5) {
                        Text(dayTitle)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(Palette.ink)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Palette.accent.opacity(0.8))
                            .rotationEffect(.degrees(showDayPicker ? 180 : 0))
                    }
                    Text(daySubtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Palette.inkSoft)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 5)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("选择日期")

            Spacer()

            Button { shift(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.glass)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .glassCard(cornerRadius: 22)
    }

    private var dayTitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f.string(from: cursor)
    }

    private var daySubtitle: String {
        var s = Store.weekday(cursor)
        if Calendar.current.isDateInToday(cursor) { s += " · 今天" }
        return s
    }

    private func shift(_ delta: Int) {
        if let d = Calendar.current.date(byAdding: .day, value: delta, to: cursor) {
            cursor = d
        }
    }

    private func pickDay(_ d: Date) {
        withAnimation(.snappy(duration: 0.24)) {
            pickerMonth = d
            showDayPicker = false
        }
        cursor = Calendar.current.startOfDay(for: d)
    }

    // MARK: 锁定
    //
    // 不用红/绿：这两个颜色在屏幕上亮度接近、又都很饱和，来回切换最扎眼。
    // 改成「锁定=中性灰、解锁=品牌蓝」——
    // 锁定是常态，应该安静地退到背景里；解锁是临时编辑态，才需要被看见。
    // 同时带上文字，不靠颜色单独传达状态。

    private var lockButton: some View {
        Button {
            if unlocked {
                store.unlockedDays.remove(dayKey)
                stopIdleTimer()
            } else {
                store.unlockedDays.insert(dayKey)
                startIdleTimer()
                haptic()
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: unlocked ? "lock.open.fill" : "lock.fill")
                    .font(.system(size: 11, weight: .bold))
                Text(unlocked ? "已解锁" : "已锁定")
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(unlocked ? Color.white : Palette.inkSoft)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                Capsule().fill(unlocked ? Palette.accent : Color.white.opacity(0.55))
            )
            .overlay(
                Capsule().strokeBorder(unlocked ? Color.clear : Color.black.opacity(0.06),
                                       lineWidth: 1)
            )
            .shadow(color: unlocked ? Palette.accent.opacity(0.22) : Color.clear, radius: 7, y: 3)
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.18), value: unlocked)
        .accessibilityLabel(unlocked ? "已解锁，点按锁定" : "已锁定，点按解锁")
    }

    private func startIdleTimer() {
        stopIdleTimer()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 90, repeats: false) { _ in
            Task { @MainActor in store.unlockedDays.removeAll() }
        }
    }

    private func stopIdleTimer() {
        idleTimer?.invalidate()
        idleTimer = nil
    }

    /// 每次改动都重新计时，避免记到一半被锁掉
    private func resetIdle() {
        if unlocked { startIdleTimer() }
    }

    // MARK: 工人卡片

    private func workerCard(_ w: Worker) -> some View {
        let e = store.entry(w.id, dayKey)
        let note = store.note(w.id, dayKey)

        return VStack(spacing: 9) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(tint(e).opacity(0.15))
                        .frame(width: 34, height: 34)
                    Text(String(w.name.prefix(1)))
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(tint(e))
                }

                Text(w.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .layoutPriority(1)

                // 没写备注时，在姓名后面挂一个「＋备注」的小胶囊当入口；
                // 写过了就不再占头行，改成卡片下方的一行正文。
                if note == nil {
                    noteAddChip(w)
                }

                Spacer(minLength: 6)

                Text(tagText(e))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint(e))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(tint(e).opacity(0.13)))
            }

            HStack(spacing: 7) {
                chip("半天", on: isKind(e, .half), tint: Palette.accent2) { tapKind(.half, w) }
                chip("一天", on: isKind(e, .full), tint: Palette.accent) { tapKind(.full, w) }
                chip("休息", on: isKind(e, .rest), tint: Palette.orange) { tapKind(.rest, w) }
                chip(hoursLabel(e), on: isHours(e), tint: Palette.green) { tapHours(w) }
            }

            if let note {
                noteRow(w, note)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .glassCard(cornerRadius: 20)
        .opacity(unlocked ? 1 : 0.82)
    }

    /// 空备注时的入口：贴在姓名后面，不占卡片高度
    private func noteAddChip(_ w: Worker) -> some View {
        Button { openNote(w) } label: {
            HStack(spacing: 3) {
                Image(systemName: "plus")
                    .font(.system(size: 9, weight: .bold))
                Text("备注")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(Palette.inkSoft.opacity(unlocked ? 0.95 : 0.45))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .overlay(Capsule().strokeBorder(Palette.inkSoft.opacity(0.25), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("给\(w.name)写备注")
    }

    /// 有备注时显示在胶囊行下方：淡蓝底一行小字，点整行可改
    private func noteRow(_ w: Worker, _ note: String) -> some View {
        Button { openNote(w) } label: {
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "text.alignleft")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.accent.opacity(0.85))
                    .padding(.top, 2)

                Text(note)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Palette.ink.opacity(0.82))
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "pencil")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.inkSoft.opacity(0.55))
                    .padding(.top, 2)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Palette.accent.opacity(0.07))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(w.name)的备注：\(note)，点按修改")
    }

    private func openNote(_ w: Worker) {
        guard unlocked else { flash("先点右上角解锁才能修改"); return }
        haptic()
        noteTarget = w
    }

    private func chip(_ title: String, on: Bool, tint: Color,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(on ? Color.white : Palette.ink.opacity(unlocked ? 0.78 : 0.34))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Capsule().fill(on ? tint : Color.white.opacity(0.5)))
                .overlay(
                    Capsule().stroke(on ? Color.clear : Color.black.opacity(0.06), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.12), value: on)
    }

    // MARK: 记录操作

    private func tapKind(_ kind: Entry, _ w: Worker) {
        guard unlocked else { flash("先点右上角解锁才能修改"); return }
        let wasComplete = store.allRecorded(dayKey)
        // 再点一次已选中的项 = 取消记录，与 Obj-C 版行为一致
        if isKind(store.entry(w.id, dayKey), kind) {
            store.setEntry(nil, for: w.id, day: dayKey)
        } else {
            store.setEntry(kind, for: w.id, day: dayKey)
        }
        haptic()
        resetIdle()
        autoLockIfJustCompleted(wasComplete)
    }

    private func tapHours(_ w: Worker) {
        guard unlocked else { flash("先点右上角解锁才能修改"); return }
        if let cur = store.entry(w.id, dayKey), case .hours(let h) = cur {
            hoursText = Entry.trim(h)
        } else {
            hoursText = Entry.trim(store.data.hpd)
        }
        hoursTarget = w
    }

    private func commitHours() {
        guard let w = hoursTarget else { return }
        let raw = hoursText
            .replacingOccurrences(of: "，", with: ".")
            .replacingOccurrences(of: "。", with: ".")
            .trimmingCharacters(in: .whitespaces)
        guard let h = Double(raw), h > 0, h <= 24 else {
            hoursTarget = nil
            flash("小时数填得不对")
            return
        }
        let wasComplete = store.allRecorded(dayKey)
        store.setEntry(.hours(h), for: w.id, day: dayKey)
        haptic()
        resetIdle()
        hoursTarget = nil
        autoLockIfJustCompleted(wasComplete)
    }

    /// 最后一个工人记完的那一刻自动上锁。
    /// 只认「从没记全 → 记全」这一次跳变：解锁后回头改一个已记全的日子不会被立刻锁住。
    private func autoLockIfJustCompleted(_ wasComplete: Bool) {
        guard !wasComplete, store.allRecorded(dayKey) else { return }
        store.unlockedDays.remove(dayKey)
        stopIdleTimer()
        flash("所有人都记好了，已自动上锁")
    }

    // MARK: 底部批量操作

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button {
                guard unlocked else { flash("先点右上角解锁才能修改"); return }
                let wasComplete = store.allRecorded(dayKey)
                let n = store.fillAll(dayKey)
                if n > 0 {
                    haptic()
                    resetIdle()
                }
                if !wasComplete, store.allRecorded(dayKey) {
                    store.unlockedDays.remove(dayKey)
                    stopIdleTimer()
                    flash("已记好全部 \(store.activeWorkers.count) 人 · 已上锁")
                } else if n > 0 {
                    flash("已把 \(n) 人记为一天")
                } else {
                    flash("今天都已经记过了")
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "wand.and.stars")
                    Text("全部一天")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Capsule().fill(Color.white.opacity(0.55)))
                .overlay(Capsule().strokeBorder(Color.black.opacity(0.06), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                guard let s = store.daySummary(dayKey) else {
                    flash("这一天还没记录")
                    return
                }
                UIPasteboard.general.string = s
                haptic()
                flash("已复制，可直接粘贴到微信")
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.doc")
                    Text("复制文字")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Capsule().fill(Palette.accent))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    // MARK: 小工具

    private func isKind(_ e: Entry?, _ k: Entry) -> Bool { e == k }

    private func isHours(_ e: Entry?) -> Bool {
        guard let e else { return false }
        if case .hours = e { return true }
        return false
    }

    private func hoursLabel(_ e: Entry?) -> String {
        if let e, case .hours(let h) = e { return Entry.trim(h) + "h" }
        return "自定义"
    }

    private func tint(_ e: Entry?) -> Color {
        guard let e else { return Palette.inkSoft }
        switch e {
        case .rest:  return Palette.orange
        case .half:  return Palette.accent2
        case .full:  return Palette.accent
        case .hours: return Palette.green
        }
    }

    private func tagText(_ e: Entry?) -> String {
        guard let e else { return "未记" }
        switch e {
        case .half:         return "半天"
        case .full:         return "一天"
        case .rest:         return "休息"
        case .hours(let h): return Entry.trim(h) + " 小时"
        }
    }

    private func haptic() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func flash(_ msg: String) {
        withAnimation { toast = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
            withAnimation { toast = nil }
        }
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
                .padding(.bottom, 92)
                .transition(.opacity)
        }
    }
}

// MARK: - 备注编辑弹层
//
// 只用来写文字，没有危险操作，所以做成小高度玻璃 sheet。
// 保存逻辑全在这里，父视图只负责把 noteTarget 置上、拿回调弹气泡。

struct NoteEditorSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    let worker: Worker
    let day: String
    /// 完成回调：传入要显示的气泡文案，空串表示不提示
    var onDone: (String) -> Void = { _ in }

    @State private var text = ""
    @State private var didLoad = false
    @FocusState private var focused: Bool

    private var dayTitle: String {
        guard let d = Store.dayFormatter.date(from: day) else { return day }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: d)
    }

    private var entryLabel: String {
        guard let e = store.entry(worker.id, day) else { return "未记工时" }
        return e.shortLabel(hpd: store.data.hpd)
    }

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            AuroraBackground()

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("备注")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(Palette.ink)
                        Text("\(worker.name) · \(dayTitle) · \(entryLabel)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Palette.inkSoft)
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
                .padding(.top, 14)

                TextField("比如：上午城南工地，下午北苑", text: $text, axis: .vertical)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2...4)
                    .focused($focused)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.white.opacity(0.58))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.black.opacity(0.06), lineWidth: 1)
                    )

                Text("写在哪儿干活、上午下午各在哪，方便月底对账时回看")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.inkSoft)

                HStack(spacing: 10) {
                    if !text.isEmpty {
                        Button {
                            store.setNote(nil, for: worker.id, day: day)
                            onDone("已清除备注")
                            dismiss()
                        } label: {
                            Text("清除")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Palette.rose)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Capsule().fill(Color.white.opacity(0.55)))
                                .overlay(Capsule().strokeBorder(Color.black.opacity(0.06), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        store.setNote(trimmed, for: worker.id, day: day)
                        onDone(trimmed.isEmpty ? "已清除备注" : "备注已保存")
                        dismiss()
                    } label: {
                        Text("保存")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Capsule().fill(Palette.accent))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 10)
        }
        .presentationDetents([.height(340)])
        .presentationDragIndicator(.visible)
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            text = store.note(worker.id, day) ?? ""
            // 等 sheet 上移动画结束再拉键盘，否则键盘弹一半会被动画顶掉
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                focused = true
            }
        }
    }
}

// MARK: - 记工页日期选择面板
//
// 直接从日期条下面长出来（内联展开），不走底部 sheet：手指刚点在日期上，
// 面板就在指尖下方，不用把手移到屏幕底部。
// 格子里带状态点：蓝 = 当天全部工人记完，橙 = 只记了一部分，无点 = 没记。

struct DayPickerPanel: View {
    @EnvironmentObject var store: Store
    @Binding var month: Date
    let selected: Date
    let onPick: (Date) -> Void

    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    private var gridCells: [Date?] { store.monthGrid(for: month) }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Button { shift(-1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.glass)

                Spacer()

                Text(Store.monthTitle(month))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.ink)

                Spacer()

                Button { shift(1) } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.glass)
            }
            .padding(.horizontal, 2)

            HStack(spacing: 4) {
                ForEach(weekdays, id: \.self) { w in
                    Text(w)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Palette.inkSoft)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7),
                spacing: 4
            ) {
                ForEach(gridCells.indices, id: \.self) { i in
                    if let date = gridCells[i] {
                        dayCell(date)
                    } else {
                        Color.clear.frame(height: 38)
                    }
                }
            }

            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    dotLegend(color: Palette.accent, text: "记全")
                    dotLegend(color: Palette.orange, text: "未记完")
                }
                Spacer()
                Button {
                    onPick(Date())
                } label: {
                    Text("回到今天")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Palette.accent.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .padding(12)
        .glassCard(cornerRadius: 22)
    }

    private func shift(_ delta: Int) {
        if let m = Calendar.current.date(byAdding: .month, value: delta, to: month) {
            month = m
        }
    }

    private func dayCell(_ date: Date) -> some View {
        let key = Store.key(date)
        let isSelected = Calendar.current.isDate(date, inSameDayAs: selected)
        let isToday = Calendar.current.isDateInToday(date)
        let hasRecord = store.data.days[key] != nil
        let allDone = store.allRecorded(key)
        let dayNum = Calendar.current.component(.day, from: date)

        return Button {
            onPick(date)
        } label: {
            VStack(spacing: 2) {
                Text("\(dayNum)")
                    .font(.system(size: 13, weight: isSelected ? .bold : .medium, design: .rounded))
                    .foregroundStyle(isSelected ? Color.white : Palette.ink)
                Circle()
                    .fill(dotColor(hasRecord: hasRecord, allDone: allDone, isSelected: isSelected))
                    .frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Palette.accent
                          : (isToday ? Palette.accent.opacity(0.10) : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isToday && !isSelected ? Palette.accent.opacity(0.65) : .clear,
                                  lineWidth: 1.2)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func dotColor(hasRecord: Bool, allDone: Bool, isSelected: Bool) -> Color {
        guard hasRecord else { return .clear }
        if isSelected { return Color.white.opacity(allDone ? 0.95 : 0.55) }
        return allDone ? Palette.accent : Palette.orange
    }

    private func dotLegend(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 10.5))
                .foregroundStyle(Palette.inkSoft)
        }
    }
}
