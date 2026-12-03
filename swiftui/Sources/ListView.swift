import SwiftUI

struct Record: Identifiable {
    let id: String
    let worker: Worker
    let day: String
    let entry: Entry
}

struct ListView: View {
    @EnvironmentObject var store: Store

    private var records: [Record] {
        var out: [Record] = []
        for (day, rec) in store.data.days {
            for (wid, e) in rec {
                guard let w = store.data.workers.first(where: { $0.id == wid }) else { continue }
                out.append(Record(id: "\(wid)|\(day)", worker: w, day: day, entry: e))
            }
        }
        return out.sorted { $0.day > $1.day }
    }

    private var groups: [(day: String, items: [Record])] {
        Dictionary(grouping: records, by: { $0.day })
            .map { (day: $0.key, items: $0.value.sorted { $0.worker.name < $1.worker.name }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView {
                VStack(spacing: 14) {
                    PageHeader(title: "明细",
                               subtitle: "共 \(records.count) 条记录")
                        .padding(.top, 6)

                    if records.isEmpty {
                        emptyState
                    } else {
                        ForEach(groups, id: \.day) { group in
                            daySection(group.day, group.items)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Palette.inkSoft.opacity(0.5))
            Text("还没有任何记录")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
        .glassCard(cornerRadius: 24)
    }

    private func daySection(_ day: String, _ items: [Record]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(prettyDay(day))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text("\(items.count) 人")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.inkSoft)
            }
            .padding(.horizontal, 4)

            GlassEffectContainer(spacing: 8) {
                VStack(spacing: 8) {
                    ForEach(items) { r in
                        row(r)
                    }
                }
            }
        }
    }

    private func row(_ r: Record) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(tint(r.entry).opacity(0.14))
                    .frame(width: 32, height: 32)
                Text(String(r.worker.name.prefix(1)))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint(r.entry))
            }

            Text(r.worker.name)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.ink)

            Spacer()

            Text(r.entry.shortLabel(hpd: store.data.hpd))
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(tint(r.entry))

            Text("\(Fmt.days(r.entry.workDays(hpd: store.data.hpd))) 工")
                .font(.system(size: 12))
                .foregroundStyle(Palette.inkSoft)
                .frame(width: 40, alignment: .trailing)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .glassCard(cornerRadius: 16)
    }

    private func tint(_ e: Entry) -> Color {
        switch e {
        case .rest: return Palette.orange
        case .half: return Palette.accent2
        default:    return Palette.green
        }
    }

    private func prettyDay(_ key: String) -> String {
        guard let date = Store.dayFormatter.date(from: key) else { return key }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: date)
    }
}
