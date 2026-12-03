import Foundation
import Combine

// MARK: - 数据模型
// 与网页版 / UIKit 版共用同一套存储格式：
//   0.5 = 半天, 1 = 一天, {"r":1} = 休息, {"h":6} = 6 小时

struct Worker: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var wage: Double?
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

    var isRest: Bool {
        if case .rest = self { return true }
        return false
    }

    static func trim(_ v: Double) -> String {
        v == v.rounded() ? String(Int(v)) : String(format: "%g", v)
    }
}

struct StoreData: Codable {
    var workers: [Worker]
    var entries: [String: [String: Entry]]
    var hpd: Double
}

// MARK: - Store

@MainActor
final class Store: ObservableObject {
    @Published private(set) var data: StoreData
    @Published var unlockedDays: Set<String> = []

    private let storageKey = "gongshi_v1"

    init() {
        if let raw = UserDefaults.standard.string(forKey: "gongshi_v1"),
           let d = raw.data(using: .utf8),
           let parsed = try? JSONDecoder().decode(StoreData.self, from: d) {
            data = parsed
        } else {
            data = StoreData(
                workers: [
                    Worker(id: "w1", name: "王辰光", wage: nil),
                    Worker(id: "w2", name: "张连旺", wage: nil),
                    Worker(id: "w3", name: "田仲双", wage: nil),
                    Worker(id: "w4", name: "二樊",   wage: nil),
                    Worker(id: "w5", name: "杨柳军", wage: nil),
                    Worker(id: "w6", name: "张如松", wage: nil)
                ],
                entries: [:],
                hpd: 9
            )
        }
    }

    // MARK: 持久化

    func save() {
        guard let d = try? JSONEncoder().encode(data),
              let s = String(data: d, encoding: .utf8) else { return }
        UserDefaults.standard.set(s, forKey: storageKey)
    }

    func exportJSON() -> String {
        guard let d = try? JSONEncoder().encode(data) else { return "{}" }
        return String(data: d, encoding: .utf8) ?? "{}"
    }

    func importJSON(_ s: String) -> Bool {
        guard let raw = s.data(using: .utf8),
              let parsed = try? JSONDecoder().decode(StoreData.self, from: raw) else { return false }
        data = parsed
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

    // MARK: 记录读写

    func entry(_ workerID: String, _ day: String) -> Entry? {
        data.entries[workerID]?[day]
    }

    func setEntry(_ e: Entry?, for workerID: String, day: String) {
        var byDay = data.entries[workerID] ?? [:]
        if let e { byDay[day] = e } else { byDay.removeValue(forKey: day) }
        data.entries[workerID] = byDay
        save()
    }

    // MARK: 统计

    func totalDays(_ workerID: String) -> Double {
        guard let m = data.entries[workerID] else { return 0 }
        return m.values.reduce(0) { $0 + $1.workDays(hpd: data.hpd) }
    }

    func totalWage(_ worker: Worker) -> Double? {
        guard let wage = worker.wage, wage > 0 else { return nil }
        return totalDays(worker.id) * wage
    }

    /// 当前这个月每一天的日期（含前后补齐），用于日历网格
    func monthGrid(for month: Date) -> [Date?] {
        let cal = Calendar.current
        guard let range = cal.range(of: .day, in: .month, for: month),
              let first = cal.date(from: cal.dateComponents([.year, .month], from: month))
        else { return [] }

        let weekday = cal.component(.weekday, from: first)   // 1 = 周日
        let leading = (weekday - 1 + 7) % 7                   // 周一为一周起点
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
        data.workers.append(Worker(id: id, name: name, wage: nil))
        save()
    }

    func removeWorker(_ id: String) {
        data.workers.removeAll { $0.id == id }
        data.entries.removeValue(forKey: id)
        save()
    }

    func setWage(_ wage: Double?, for id: String) {
        guard let i = data.workers.firstIndex(where: { $0.id == id }) else { return }
        data.workers[i].wage = wage
        save()
    }

    func setHPD(_ v: Double) {
        data.hpd = (v > 0 && v <= 24) ? v : 9
        save()
    }
}
