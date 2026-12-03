import SwiftUI
import UIKit

struct EntryView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var scenePhase

    @State private var cursor = Date()
    @State private var editing: Worker?
    @State private var idleTimer: Timer?

    private var dayKey: String { Store.key(cursor) }
    private var unlocked: Bool { store.unlockedDays.contains(dayKey) }

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView {
                VStack(spacing: 14) {
                    HStack(alignment: .top) {
                        PageHeader(title: "记工",
                                   subtitle: "默认一天 \(Fmt.days(store.data.hpd)) 小时")
                        Spacer(minLength: 8)
                        lockButton
                    }
                    .padding(.top, 6)

                    dateBar

                    GlassEffectContainer(spacing: 12) {
                        VStack(spacing: 12) {
                            ForEach(store.data.workers) { worker in
                                workerRow(worker)
                            }
                        }
                    }

                    Text(unlocked ? "已解锁，90 秒无操作会自动锁定"
                                  : "当天记录已锁定，点右上角解锁后才能修改")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.inkSoft)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(item: $editing) { worker in
            EntrySheet(workerID: worker.id, dayKey: dayKey, date: cursor)
                .environmentObject(store)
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
        .onDisappear { stopIdleTimer() }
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
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "EEEE"
        var s = f.string(from: cursor)
        if Calendar.current.isDateInToday(cursor) { s += " · 今天" }
        return s
    }

    private func shift(_ delta: Int) {
        if let d = Calendar.current.date(byAdding: .day, value: delta, to: cursor) {
            cursor = d
        }
    }

    // MARK: 锁定

    private var lockButton: some View {
        Button {
            if unlocked {
                store.unlockedDays.remove(dayKey)
                stopIdleTimer()
            } else {
                store.unlockedDays.insert(dayKey)
                startIdleTimer()
            }
        } label: {
            Image(systemName: unlocked ? "lock.open.fill" : "lock.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(unlocked ? Palette.orange : Palette.accent)
                .frame(width: 40, height: 40)
        }
        .buttonStyle(.glass)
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

    // MARK: 工人行

    private func workerRow(_ worker: Worker) -> some View {
        let entry = store.entry(worker.id, dayKey)

        return Button {
            guard unlocked else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            editing = worker
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(tint(for: entry).opacity(0.16))
                        .frame(width: 40, height: 40)
                    Text(String(worker.name.prefix(1)))
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(tint(for: entry))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(worker.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text(detail(for: entry))
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.inkSoft)
                }

                Spacer()

                Text(shortValue(for: entry))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint(for: entry))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(tint(for: entry).opacity(0.12))
                    )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(cornerRadius: 20)
        .opacity(unlocked ? 1 : 0.72)
    }

    private func tint(for entry: Entry?) -> Color {
        guard let entry else { return Palette.inkSoft }
        switch entry {
        case .rest: return Palette.orange
        case .half: return Palette.accent2
        default:    return Palette.green
        }
    }

    private func shortValue(for entry: Entry?) -> String {
        guard let entry else { return "未记" }
        switch entry {
        case .rest:         return "休"
        case .full:         return "1"
        case .half:         return "0.5"
        case .hours(let h): return "\(Entry.trim(h))h"
        }
    }

    private func detail(for entry: Entry?) -> String {
        guard let entry else { return "点一下记录工时" }
        switch entry {
        case .rest:         return "今天休息"
        case .full:         return "一整天 · \(Fmt.days(store.data.hpd)) 小时"
        case .half:         return "半天 · \(Fmt.days(store.data.hpd / 2)) 小时"
        case .hours(let h): return "\(Entry.trim(h)) 小时 · \(Fmt.days(h / store.data.hpd)) 工日"
        }
    }
}

// MARK: - 记录弹层

struct EntrySheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    let workerID: String
    let dayKey: String
    let date: Date

    @State private var custom: Double = 6

    private var worker: Worker? {
        store.data.workers.first { $0.id == workerID }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(white: 0.97), Color(white: 0.92)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 12) {
                Capsule()
                    .fill(Palette.inkSoft.opacity(0.3))
                    .frame(width: 36, height: 5)
                    .padding(.top, 8)

                VStack(spacing: 2) {
                    Text(worker?.name ?? "")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.ink)
                    Text(dayKey)
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.inkSoft)
                }
                .padding(.bottom, 4)

                GlassEffectContainer(spacing: 10) {
                    VStack(spacing: 10) {
                        option("半天", icon: "circle.lefthalf.filled",
                               entry: .half, tint: Palette.accent2)
                        option("一天", icon: "sun.max.fill",
                               entry: .full, tint: Palette.green)
                        option("休息", icon: "moon.zzz.fill",
                               entry: .rest, tint: Palette.orange)
                    }
                }

                hoursPicker

                Button {
                    store.setEntry(nil, for: workerID, day: dayKey)
                    dismiss()
                } label: {
                    Text("清除记录")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.rose)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                }
                .buttonStyle(.plain)
                .glassCard(cornerRadius: 18)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
        }
        .presentationDetents([.height(560)])
        .presentationDragIndicator(.hidden)
    }

    private func option(_ title: String, icon: String, entry: Entry, tint: Color) -> some View {
        let current = store.entry(workerID, dayKey)
        let selected = current == entry

        return Button {
            store.setEntry(entry, for: workerID, day: dayKey)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: 26)
                Text(title)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.ink)
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(tint)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(cornerRadius: 18, tint: selected ? tint.opacity(0.22) : nil)
    }

    private var hoursPicker: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "clock")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.accent)
                Text("自定义小时")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text("\(Entry.trim(custom)) 小时")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.accent)
            }

            HStack(spacing: 12) {
                stepButton("minus", enabled: custom > 0.5) {
                    custom = max(0.5, custom - 0.5)
                }
                Text(Entry.trim(custom))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity)
                stepButton("plus", enabled: custom < 24) {
                    custom = min(24, custom + 0.5)
                }
            }

            Button {
                store.setEntry(.hours(custom), for: workerID, day: dayKey)
                dismiss()
            } label: {
                Text("记为 \(Entry.trim(custom)) 小时")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(
                        Capsule().fill(Palette.accent)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .glassCard(cornerRadius: 20)
        .onAppear {
            custom = store.data.hpd
        }
    }

    private func stepButton(_ icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(enabled ? Palette.accent : Palette.inkSoft.opacity(0.4))
                .frame(width: 46, height: 46)
        }
        .buttonStyle(.glass)
        .disabled(!enabled)
    }
}
