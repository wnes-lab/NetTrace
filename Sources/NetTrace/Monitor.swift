import SwiftUI

extension Dictionary where Key == Category, Value == Bytes {
    func sum(_ scope: Scope) -> Bytes {
        reduce(into: Bytes()) { if $1.key.scope == scope { $0 += $1.value } }
    }
    mutating func add(_ counts: Counts) {
        for (key, value) in counts { self[key, default: Bytes()] += value }
    }
}

struct Ledger: Codable {
    var days = [Date: Counts]()
    mutating func record(_ counts: Counts, at date: Date) {
        let day = Calendar.current.startOfDay(for: date)
        if days[day] == nil {
            let cutoff = Calendar.current.date(byAdding: .day, value: -29, to: day)!
            days = days.filter { $0.key >= cutoff }
        }
        days[day, default: [:]].add(counts)
    }
    func totals(_ length: Int, at date: Date = Date()) -> Counts {
        let end = Calendar.current.startOfDay(for: date)
        let start = Calendar.current.date(byAdding: .day, value: 1-length, to: end)!
        return days.reduce(into: Counts()) { if (start...end).contains($1.key) { $0.add($1.value) } }
    }
}

@Observable @MainActor final class Monitor {
    var ledger = Ledger()
    var frame = Frame()
    var history = [Counts]()
    var status = "正在采样"
    var saveError = false
    private let file = URL.applicationSupportDirectory.appending(path: "NetTrace/usage.json")
    private var lastSave = Date()
    private var lastSample: Date?
    private var canWrite = true
    init(preview: Bool = false) {
        if preview { return }
        if FileManager.default.fileExists(atPath: file.path) {
            do { ledger = try JSONDecoder().decode(Ledger.self, from: Data(contentsOf: file)) }
            catch { canWrite = false; saveError = true }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.save() }
        }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            stream { [weak self] sample in
                DispatchQueue.main.async { [weak self] in self?.update(sample) }
                return true
            }
        }
    }
    func update(_ sample: Frame?) {
        guard var sample else {
            status = "采样中断，请重新打开"
            frame = Frame()
            return
        }
        let now = Date()
        let elapsed = now.timeIntervalSince(lastSample ?? now)
        lastSample = now
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.fcapp.clients.apex").isEmpty
        if !running || !sample.apexOwner {
            sample.counts = sample.counts.filter { $0.key.scope == .mac }
            if let amount = sample.counts.removeValue(forKey: Category(scope: .mac, name: "肥猫云核心")) {
                sample.counts[Category(scope: .mac, name: "其他代理"), default: Bytes()] += amount
            }
            sample.listening = false
            sample.nodeSeen = false
        }
        status = sample.listening ? (sample.nodeSeen ? "节点 · \(sample.nodePort)" : "未见节点 · \(sample.nodePort)") : "未检测到肥猫云"
        ledger.record(sample.counts, at: now)
        if elapsed > 2 {
            sample.counts = sample.counts.mapValues {
                Bytes(down: Int64(Double($0.down)/elapsed), up: Int64(Double($0.up)/elapsed))
            }
        }
        frame = sample
        history.append(sample.counts)
        if history.count > 60 { history.removeFirst() }
        if now.timeIntervalSince(lastSave) >= 15 { save() }
    }
    func clear() {
        ledger = Ledger()
        history = []
        canWrite = true
        save()
    }
    func save() {
        guard canWrite else { return }
        lastSave = Date()
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(ledger).write(to: file, options: .atomic)
            saveError = false
        } catch { saveError = true }
    }
}
