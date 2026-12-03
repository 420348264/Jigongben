import Foundation
import Combine

// MARK: - 数据模型
//
// 真实结构（网页版 / 壳版 / UIKit 版 / SwiftUI 版四端共用的唯一格式）：
// {
//   "workers": [{ "id": "w1", "name": "王辰光", "rate": 300 }],
//   "days":    { "2026-12-03": { "w1": 1 } },
//   "hpd": 9
// }
//
// 记录值编码：
//   0.5       半天
//   1         一天
//   {"r":1}   休息
//   {"h":6}   6 小时

struct Worker: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var rate: Double

    var hasRate: Bool { rate > 0 }
}

enum Entry: Codable, Equatable {
    case half
    case full
    case rest
    case hours(Double)

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let d = try? c.decode(Double.self) {
            if d >= 1 { self = .full }
            else if d == 0.5 { self = .half }
            else { self = .hours(max(0, d * 9)) }
            return
        }
        if let m = try? c.decode([String: Double].self) {
            if m["r"] != nil { self = .rest; return }
            if let h = m["h"] { self = .hours(h); return }
        }
        self = .full
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .half:         try c.encode(0.5)
        case .full:         try c.encode(1.0)
        case .rest:         try c.encode(["r": 1.0])
        case .hours(let h): try c.encode(["h": h])
        }
    }

    func workDays(hpd: Double) -> Double {
        switch self {
        case .rest:         return 0
        case .half:         return 0.5
        case .full:         return 1
        case .hours(let h): return hpd > 0 ? h / hpd : 0
        }
    }

    /// 日历格子里的小字
    func shortLabel(hpd: Double) -> String {
        switch self {
        case .rest:         return "休息"
        case .full:         return "一天"
        case .half:         return "半天"
        case .hours(let h): return Self.trim(h) + "小时"
        }
    }

    static func trim(_ v: Double) -> String {
        v == v.rounded() ? String(Int(v)) : String(format: "%g", v)
    }
}

struct StoreData: Codable {
    var workers: [Worker]
    var days: [String: [String: Entry]]
    var hpd: Double
}

// MARK: - Store

@MainActor
final class Store: ObservableObject {
    @Published private(set) var data: StoreData
    @Published var unlockedDays: Set<String> = []

    private let storageKey = "gongshi_v1"

    /// App 内自动备份文件，位置与 UIKit 版一致：
    /// Documents/记工本备份.json —— 开了文件共享后，在「文件」App 里能直接看到。
    static var backupURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("记工本备份.json")
    }

    init() {
        // 优先 UserDefaults；没有则回落到 Documents 里的备份文件
        if let parsed = Self.loadFromDefaults() {
            data = parsed
        } else if let parsed = Self.loadFromBackupFile() {
            data = parsed
        } else {
            data = StoreData(
                workers: [
                    Worker(id: "w1", name: "王辰光", rate: 0),
                    Worker(id: "w2", name: "张连旺", rate: 0),
                    Worker(id: "w3", name: "田仲双", rate: 0),
                    Worker(id: "w4", name: "二樊",   rate: 0),
                    Worker(id: "w5", name: "杨柳军", rate: 0),
                    Worker(id: "w6", name: "张如松", rate: 0)
                ],
                days: [:],
                hpd: 9
            )
        }
        if data.hpd <= 0 { data.hpd = 9 }
        // 保证 Documents 里的备份文件一定存在：首次安装、或主存储被清过时，
        // 分享出去才有东西可发
        save()
    }

    private static func loadFromDefaults() -> StoreData? {
        guard let raw = UserDefaults.standard.string(forKey: "gongshi_v1"),
              let d = raw.data(using: .utf8),
              let parsed = try? JSONDecoder().decode(StoreData.self, from: d) else { return nil }
        return parsed
    }

    private static func loadFromBackupFile() -> StoreData? {
        guard let d = try? Data(contentsOf: backupURL),
              let parsed = try? JSONDecoder().decode(StoreData.self, from: d) else { return nil }
        return parsed
    }

    // MARK: 持久化

    func save() {
        guard let d = try? JSONEncoder().encode(data) else { return }

        if let s = String(data: d, encoding: .utf8) {
            UserDefaults.standard.set(s, forKey: storageKey)
        }
        // 每次改动都同步一份到 Documents，换机/重装时是最后一道保险
        try? d.write(to: Self.backupURL, options: .atomic)
    }

    func exportJSON() -> String {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        guard let d = try? enc.encode(data) else { return "{}" }
        return String(data: d, encoding: .utf8) ?? "{}"
    }

    func importJSON(_ s: String) -> Bool {
        guard let raw = s.data(using: .utf8),
              let parsed = try? JSONDecoder().decode(StoreData.self, from: raw),
              !parsed.workers.isEmpty else { return false }
        data = parsed
        if data.hpd <= 0 { data.hpd = 9 }
        save()
        return true
    }

    // MARK: 日期

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    static func key(_ date: Date) -> String { dayFormatter.string(from: date) }

    // MARK: 记录读写（按天分组存储，与网页版一致）

    func entry(_ workerID: String, _ day: String) -> Entry? {
        data.days[day]?[workerID]
    }

    func setEntry(_ e: Entry?, for workerID: String, day: String) {
        var rec = data.days[day] ?? [:]
        if let e { rec[workerID] = e } else { rec.removeValue(forKey: workerID) }
        if rec.isEmpty {
            data.days.removeValue(forKey: day)
        } else {
            data.days[day] = rec
        }
        save()
    }

    // MARK: 统计

    func totalDays(_ workerID: String) -> Double {
        var sum = 0.0
        for (_, rec) in data.days {
            if let e = rec[workerID] { sum += e.workDays(hpd: data.hpd) }
        }
        return sum
    }

    /// 指定月份内的工日
    func days(_ workerID: String, inMonthOf date: Date) -> Double {
        let prefix = String(Self.key(date).prefix(7))
        var sum = 0.0
        for (day, rec) in data.days where day.hasPrefix(prefix) {
            if let e = rec[workerID] { sum += e.workDays(hpd: data.hpd) }
        }
        return sum
    }

    func totalWage(_ worker: Worker) -> Double? {
        guard worker.rate > 0 else { return nil }
        return totalDays(worker.id) * worker.rate
    }

    /// 当月日历网格（周一为一周起点，前后补空）
    func monthGrid(for month: Date) -> [Date?] {
        let cal = Calendar.current
        guard let range = cal.range(of: .day, in: .month, for: month),
              let first = cal.date(from: cal.dateComponents([.year, .month], from: month))
        else { return [] }

        let weekday = cal.component(.weekday, from: first)   // 1 = 周日
        let leading = (weekday - 1 + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for d in range {
            if let date = cal.date(byAdding: .day, value: d - 1, to: first) {
                cells.append(date)
            }
        }
        while cells.count % 7 != 0 { cells.append(nil) }
        return cells
    }

    // MARK: 工人管理

    func addWorker(_ name: String) {
        let id = "w" + String(Int(Date().timeIntervalSince1970 * 1000) % 1_000_000)
        data.workers.append(Worker(id: id, name: name, rate: 0))
        save()
    }

    func removeWorker(_ id: String) {
        data.workers.removeAll { $0.id == id }
        for day in Array(data.days.keys) {
            guard var rec = data.days[day] else { continue }
            rec.removeValue(forKey: id)
            if rec.isEmpty {
                data.days.removeValue(forKey: day)
            } else {
                data.days[day] = rec
            }
        }
        save()
    }

    func setName(_ name: String, for id: String) {
        guard let i = data.workers.firstIndex(where: { $0.id == id }) else { return }
        data.workers[i].name = name
        save()
    }

    func setRate(_ rate: Double, for id: String) {
        guard let i = data.workers.firstIndex(where: { $0.id == id }) else { return }
        data.workers[i].rate = rate
        save()
    }

    func setHPD(_ v: Double) {
        data.hpd = (v > 0 && v <= 24) ? v : 9
        save()
    }

    // MARK: 当天汇总与批量操作（对齐 UIKit 版的「全部一天」「复制文字」）

    func dayUnits(_ day: String) -> Double {
        guard let rec = data.days[day] else { return 0 }
        var sum = 0.0
        for e in rec.values { sum += e.workDays(hpd: data.hpd) }
        return sum
    }

    /// 把当天还没记的人统一记成一天，返回实际改动的人数
    @discardableResult
    func fillAll(_ day: String) -> Int {
        var rec = data.days[day] ?? [:]
        var n = 0
        for w in data.workers {
            if rec[w.id] == nil {
                rec[w.id] = .full
                n += 1
            }
        }
        if n > 0 {
            data.days[day] = rec
            save()
        }
        return n
    }

    /// 一天的文字摘要，格式与 UIKit 版「复制文字」完全一致
    func daySummary(_ day: String) -> String? {
        guard let rec = data.days[day], !rec.isEmpty else { return nil }
        var parts: [String] = []
        for w in data.workers {
            guard let e = rec[w.id] else { continue }
            let t: String
            switch e {
            case .half:         t = "半天"
            case .full:         t = "一天"
            case .rest:         t = "休息"
            case .hours(let h): t = Entry.trim(h) + "小时"
            }
            parts.append(w.name + " " + t)
        }
        guard !parts.isEmpty else { return nil }

        let date = Self.dayFormatter.date(from: day) ?? Date()
        let md = DateFormatter()
        md.locale = Locale(identifier: "zh_CN")
        md.dateFormat = "M月d日"
        return "\(md.string(from: date))（\(Self.weekday(date))）共 \(Fmt.days(dayUnits(day))) 个工\n"
             + parts.joined(separator: "、")
    }

    static func weekday(_ date: Date) -> String {
        let names = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let i = Calendar.current.component(.weekday, from: date) - 1
        return names[max(0, min(6, i))]
    }

    // MARK: 备份文件

    /// 确保 Documents 里的备份文件是最新的，返回它的 URL。
    /// 分享出去的是文件本身（不是一段文字），所以能存到 iCloud Drive / 文件 App。
    func backupFileURL() -> URL {
        if let d = try? JSONEncoder().encode(data) {
            try? d.write(to: Self.backupURL, options: .atomic)
        }
        return Self.backupURL
    }
}
