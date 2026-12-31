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
    /// 备注：{ "2026-12-23": { "w1": "上午城南工地，下午北苑" } }
    ///
    /// 单独开一个字段而不是塞进 days 的值里，是为了不破坏四端共用的
    /// 工时编码（0.5 / 1 / {r:1} / {h:6}）。旧版本读这份 JSON 会忽略未知字段，
    /// 所以带着备注的备份在网页版 / UIKit 版里仍然能正常打开。
    var notes: [String: [String: String]]? = nil
}

// MARK: - iCloud 同步状态

enum SyncState: Equatable {
    case off
    case ok(Date)
    case needsAuth
    case failed(String)
}

private enum SyncOutcome {
    case ok
    case needsAuth
    case failed(String)
}

// MARK: - Store

@MainActor
final class Store: ObservableObject {
    @Published private(set) var data: StoreData
    @Published var unlockedDays: Set<String> = []

    /// iCloud 同步：本机是主存储，iCloud 只是镜像。任何情况下都不会用 iCloud 覆盖本机。
    @Published var iCloudFolderName: String?
    @Published var syncState: SyncState = .off

    private let storageKey = "gongshi_v1"

    // iCloud 目录授权（security-scoped bookmark）
    private static let bookmarkKey = "icloud_folder_bookmark"
    private static let folderNameKey = "icloud_folder_name"
    private static let remoteFileName = "记工本备份.json"

    /// App 内自动备份文件，位置与 UIKit 版一致：
    /// Documents/记工本备份.json —— 开了文件共享后，在「文件」App 里能直接看到。
    static var backupURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("记工本备份.json")
    }

    init() {
        // 读数据的优先级：UserDefaults → 本机文件 → iCloud 镜像 → 预置默认
        // iCloud 只在「本机什么都没有」时才参与，绝不覆盖本机
        if let parsed = Self.loadFromDefaults() {
            data = parsed
        } else if let parsed = Self.loadFromBackupFile() {
            data = parsed
        } else if let parsed = Self.loadFromICloud() {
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

        iCloudFolderName = UserDefaults.standard.string(forKey: Self.folderNameKey)
        if iCloudFolderName != nil { syncState = .ok(Date()) }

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

        // iCloud 镜像：写失败只更新状态，不影响上面两处主存储
        mirrorToICloud(d)
    }

    // MARK: iCloud 镜像

    var isICloudEnabled: Bool { iCloudFolderName != nil }

    /// 让用户选一个 iCloud 文件夹，存下 bookmark，之后每次记工自动写进去
    @discardableResult
    func enableICloud(folder: URL) -> Bool {
        // ① 在授权有效期内把 bookmark 取下来，顺便看看这个文件夹里有没有旧备份
        let scoped = folder.startAccessingSecurityScopedResource()
        var bm = try? folder.bookmarkData(options: .minimalBookmark,
                                          includingResourceValuesForKeys: nil,
                                          relativeTo: nil)
        if bm == nil {
            bm = try? folder.bookmarkData()
        }
        let existing = Self.readRemote(in: folder)
        if scoped { folder.stopAccessingSecurityScopedResource() }

        guard let bookmark = bm else {
            syncState = .failed("这个文件夹存不下授权，换一个试试")
            return false
        }

        UserDefaults.standard.set(bookmark, forKey: Self.bookmarkKey)
        UserDefaults.standard.set(folder.lastPathComponent, forKey: Self.folderNameKey)
        iCloudFolderName = folder.lastPathComponent

        // ② 关键防护：本机一条记录都没有（刚重装 / 刚换机），而这个文件夹里
        //    已经有旧备份 —— 这时应该把 iCloud 的拉回来，绝不能用空数据把它盖掉。
        if data.days.isEmpty, let remote = existing, !remote.days.isEmpty {
            data = remote
            if data.hpd <= 0 { data.hpd = 9 }
            save()
            return true
        }

        // ③ 正常情况：本机为主，往 iCloud 镜像一份
        if let d = try? JSONEncoder().encode(data) {
            mirrorToICloud(d)
        }
        return true
    }

    func disableICloud() {
        UserDefaults.standard.removeObject(forKey: Self.bookmarkKey)
        UserDefaults.standard.removeObject(forKey: Self.folderNameKey)
        iCloudFolderName = nil
        syncState = .off
    }

    /// 手动补一次同步（比如刚从后台回来、或点了「立即同步」）
    func syncNow() {
        guard isICloudEnabled else { return }
        if let d = try? JSONEncoder().encode(data) {
            mirrorToICloud(d)
        }
    }

    private func mirrorToICloud(_ payload: Data) {
        guard let bookmark = UserDefaults.standard.data(forKey: Self.bookmarkKey) else { return }

        var stale = false
        guard let dir = try? URL(resolvingBookmarkData: bookmark,
                                 options: [],
                                 relativeTo: nil,
                                 bookmarkDataIsStale: &stale) else {
            syncState = .needsAuth
            return
        }
        if stale {
            // 换签名 / 重装后 bookmark 会失效，这里只是提示重选，本机数据不受影响
            syncState = .needsAuth
            return
        }

        let scoped = dir.startAccessingSecurityScopedResource()
        defer { if scoped { dir.stopAccessingSecurityScopedResource() } }

        let target = dir.appendingPathComponent(Self.remoteFileName)
        do {
            // 不用 .atomic：iCloud 目录上 rename 偶尔会被 file provider 拒绝
            try payload.write(to: target)
            syncState = .ok(Date())
        } catch {
            syncState = .failed(error.localizedDescription)
        }
    }

    /// 只在本机完全没有数据时才调用（重装、换机）
    private static func loadFromICloud() -> StoreData? {
        guard let bookmark = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var stale = false
        guard let dir = try? URL(resolvingBookmarkData: bookmark,
                                 options: [],
                                 relativeTo: nil,
                                 bookmarkDataIsStale: &stale) else { return nil }

        let scoped = dir.startAccessingSecurityScopedResource()
        defer { if scoped { dir.stopAccessingSecurityScopedResource() } }
        return readRemote(in: dir)
    }

    /// 从指定目录读 iCloud 镜像文件
    private static func readRemote(in dir: URL) -> StoreData? {
        let f = dir.appendingPathComponent(remoteFileName)
        guard let d = try? Data(contentsOf: f),
              let parsed = try? JSONDecoder().decode(StoreData.self, from: d) else { return nil }
        return parsed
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

    // MARK: 备注（每天每人一条自由文本，独立于工时值存储）

    func note(_ workerID: String, _ day: String) -> String? {
        guard let s = data.notes?[day]?[workerID], !s.isEmpty else { return nil }
        return s
    }

    func setNote(_ text: String?, for workerID: String, day: String) {
        let t = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var byDay = data.notes ?? [:]
        var rec = byDay[day] ?? [:]
        if t.isEmpty {
            rec.removeValue(forKey: workerID)
        } else {
            rec[workerID] = t
        }
        if rec.isEmpty {
            byDay.removeValue(forKey: day)
        } else {
            byDay[day] = rec
        }
        data.notes = byDay.isEmpty ? nil : byDay
        save()
    }

    /// 某人某月写过备注的日期，按日期倒序
    func monthNoteDays(_ workerID: String, inMonthOf month: Date) -> [String] {
        let prefix = Self.monthKey(month)
        guard let notes = data.notes else { return [] }
        return notes.keys
            .filter { $0.hasPrefix(prefix) && !(notes[$0]?[workerID] ?? "").isEmpty }
            .sorted(by: >)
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
        let prefix = Self.monthKey(date)
        var sum = 0.0
        for (day, rec) in data.days where day.hasPrefix(prefix) {
            if let e = rec[workerID] { sum += e.workDays(hpd: data.hpd) }
        }
        return sum
    }

    // MARK: 按月统计（汇总页 / 明细页的月份调节用这一组）

    static func monthKey(_ date: Date) -> String { String(key(date).prefix(7)) }

    static func monthTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f.string(from: date)
    }

    /// 该月所有工人的工日合计
    func monthUnits(_ month: Date) -> Double {
        var sum = 0.0
        for w in data.workers { sum += days(w.id, inMonthOf: month) }
        return sum
    }

    /// 该月有出勤记录的人数
    func monthWorkingCount(_ month: Date) -> Int {
        data.workers.filter { days($0.id, inMonthOf: month) > 0 }.count
    }

    func wage(_ worker: Worker, inMonthOf month: Date) -> Double? {
        guard worker.rate > 0 else { return nil }
        return days(worker.id, inMonthOf: month) * worker.rate
    }

    func hasRecords(inMonthOf month: Date) -> Bool {
        let prefix = Self.monthKey(month)
        return data.days.keys.contains { $0.hasPrefix(prefix) }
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
        // 表头是「一 二 三 四 五 六 日」，所以要按周一起点算前面补几格：
        // 周一补 0 格、周二补 1 格……周日补 6 格。（之前用周日口径算，整月都错位一天）
        let leading = (weekday - 2 + 7) % 7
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
        // 备注也跟着删掉，不然会留下找不到主人的孤儿文本
        if var notes = data.notes {
            for day in Array(notes.keys) {
                var rec = notes[day] ?? [:]
                rec.removeValue(forKey: id)
                if rec.isEmpty {
                    notes.removeValue(forKey: day)
                } else {
                    notes[day] = rec
                }
            }
            data.notes = notes.isEmpty ? nil : notes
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

    /// 这一天是不是每个工人都已经记过（休息也算记过），用于自动上锁
    func allRecorded(_ day: String) -> Bool {
        guard !data.workers.isEmpty, let rec = data.days[day] else { return false }
        return data.workers.allSatisfy { rec[$0.id] != nil }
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
