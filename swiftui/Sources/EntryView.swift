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

                    GlassEffectContainer(spacing: 10) {
                        VStack(spacing: 10) {
                            ForEach(store.data.workers) { w in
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
        .onChange(of: cursor) { _, _ in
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

            VStack(spacing: 1) {
                Text(dayTitle)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.ink)
                Text(daySubtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Palette.inkSoft)
            }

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

        return VStack(spacing: 9) {
            HStack(spacing: 10) {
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
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .glassCard(cornerRadius: 20)
        .opacity(unlocked ? 1 : 0.82)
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
                    flash("已记好全部 \(store.data.workers.count) 人 · 已上锁")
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
