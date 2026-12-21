import Foundation

enum Scope: String, Codable, CaseIterable {
    case node = "仅节点", proxy = "肥猫云入口", core = "核心外联", mac = "全机外联"
}

struct Bytes: Codable, Equatable {
    var down: Int64 = 0
    var up: Int64 = 0
    var total: Int64 { down + up }
    static func += (lhs: inout Self, rhs: Self) {
        lhs.down += rhs.down
        lhs.up += rhs.up
    }
    func delta(_ old: Self) -> Self {
        Self(down: max(0, down - old.down), up: max(0, up - old.up))
    }
}

struct Category: Hashable, Codable {
    let scope: Scope
    let name: String
}
typealias Counts = [Category: Bytes]

struct Frame {
    var counts = Counts()
    var listening = false
    var port = 7890
    var sockets = 0
    var apexOwner = false
    var nodePort = 14551
    var nodeSeen = false
}

struct Meter {
    var previous = [String: Bytes]()
    var ready = false
    var names = [Int32: String]()

    mutating func read(_ lines: [String], port: Int, tunnel: String?, nodePort: Int = 14551,
                       nameForPID: (Int32) -> String?) -> Frame {
        var current = [String: Bytes]()
        var owners = Set<String>()
        var process = ""
        var pid: Int32 = 0
        var nodeOwners = Set<String>()
        var samples = [(String, Int32, String, String, Bytes)]()
        let listener = "127.0.0.1:\(port)"
        for line in lines {
            let fields = line.split(separator: ",", omittingEmptySubsequences: false)
            guard fields.count >= 5 else { continue }
            let label = fields.dropLast(4).joined(separator: ",")
            guard label.contains("<->") else {
                process = label
                pid = Int32(label.split(separator: ".").last ?? "") ?? 0
                continue
            }
            if label.hasPrefix("tcp4 \(listener)<->") || label.hasPrefix("tcp4 *:\(port)<->") {
                owners.insert(process)
            }
            guard let down = Int64(fields[fields.count-3]), let up = Int64(fields[fields.count-2]) else { continue }
            let iface = String(fields[fields.count-4])
            if label.hasSuffix(":\(nodePort)") || label.hasSuffix(".\(nodePort)") {
                nodeOwners.insert(process)
            }
            let key = process + "|" + label
            let value = Bytes(down: down, up: up)
            current[key] = value
            guard ready else { continue }
            let diff = value.delta(previous[key] ?? Bytes())
            if diff.total > 0 { samples.append((process, pid, label, iface, diff)) }
        }
        previous = current
        ready = true
        var result = Frame(listening: !owners.isEmpty, port: port, sockets: current.count)
        result.apexOwner = owners.contains { owner in
            let name = owner.split(separator: ".").first ?? ""
            return name.count >= 12 && name.allSatisfy(\.isHexDigit)
        }
        result.nodeSeen = !owners.isDisjoint(with: nodeOwners)
        result.nodePort = nodePort
        var inputs = [(String, Bytes)]()
        var outputs = [Bytes]()
        if names.count > 1024 { names.removeAll() }
        for (proc, id, label, iface, amount) in samples {
            let core = owners.contains(proc)
            let loop = label.hasSuffix("<->" + listener) || label.hasSuffix("<->::1.\(port)")
            let tun = iface == tunnel && !owners.isEmpty
            let physical = iface.hasPrefix("en") || iface.hasPrefix("ppp") || iface.hasPrefix("bridge")
            guard loop || tun || physical else { continue }
            if names[id] == nil { names[id] = nameForPID(id) }
            let app = names[id] ?? String(proc.split(separator: ".").dropLast().joined(separator: "."))
            if (loop || tun) && !core {
                inputs.append((app,amount))
                result.counts[Category(scope: .proxy, name: app), default: Bytes()] += amount
            } else if physical && !loop {
                result.counts[Category(scope: .mac, name: core ? "肥猫云核心" : app), default: Bytes()] += amount
                if core {
                    let remote = label.components(separatedBy: "<->").last ?? ""
                    let separator: Character = label.hasPrefix("tcp6") || label.hasPrefix("udp6") ? "." : ":"
                    if let split = remote.lastIndex(of: separator), Int(remote[remote.index(after: split)...]) == nodePort {
                        outputs.append(amount)
                    }
                    let host = remote.lastIndex(of: separator).map { String(remote[..<$0]) } ?? remote
                    result.counts[Category(scope: .core, name: host == "*" ? "未指定地址" : host), default: Bytes()] += amount
                }
            }
        }
        // Only count node-side bytes. Never distribute unmatched traffic proportionally.
        let matches = outputs.map { outbound in
            inputs.indices.filter { i in
                let inbound = inputs[i].1
                guard inbound.total >= 4096 else { return false }
                func similar(_ a: Int64, _ b: Int64) -> Bool {
                    abs(a-b) <= 256 + max(a,b)/20
                }
                return similar(inbound.down, outbound.down) && similar(inbound.up, outbound.up)
            }
        }
        let frequency = Dictionary(grouping: matches.flatMap { $0 }, by: { $0 })
        for (bytes, candidates) in zip(outputs, matches) {
            var name = "未归属"
            if candidates.count == 1, let i = candidates.first, frequency[i]?.count == 1 {
                name = inputs[i].0
            }
            result.counts[Category(scope: .node, name: name), default: Bytes()] += bytes
        }
        return result
    }
}
