import Testing
import Foundation
@testable import NetTrace

@Test func accounting() {
    var meter = Meter()
    func sample(_ value: Int, connected: Bool = true) -> Frame {
        var lines = ["Browser, Inc.11,,0,0,",
                     "tcp4 198.18.0.1:111<->1.2.3.4:80,utun6,\(value),0,"]
        if connected { lines.append("tcp4 127.0.0.1:123<->127.0.0.1:7890,lo0,\(value),4,") }
        lines += ["core.33,,0,0,", "tcp4 127.0.0.1:7890<->*:*,,,,",
                  "tcp4 127.0.0.1:7890<->127.0.0.1:123,lo0,4,\(value),",
                  "tcp4 10.0.0.1:122<->8.8.8.8:443,en0,\(value),3,"]
        return meter.read(lines, port: 7890, tunnel: "utun6") { _ in nil }
    }
    #expect(sample(100).counts.isEmpty)
    let frame = sample(120)
    #expect(frame.listening)
    #expect(frame.counts[Category(scope: .proxy, name: "Browser, Inc")]?.total == 40)
    #expect(frame.counts[Category(scope: .core, name: "8.8.8.8")]?.total == 20)
    #expect(frame.counts.sum(.mac).total == 20)
    #expect(sample(120, connected: false).counts.isEmpty)
    #expect(sample(4).counts.sum(.proxy).total == 8)
}

@Test func retention() throws {
    var ledger = Ledger()
    let now = Date()
    for offset in -31...0 {
        ledger.record([Category(scope: .mac, name: "App"): Bytes(down: 1, up: 2)],
                      at: Calendar.current.date(byAdding: .day, value: offset, to: now)!)
    }
    let copy = try JSONDecoder().decode(Ledger.self, from: JSONEncoder().encode(ledger))
    #expect(copy.days.count == 30)
    #expect(copy.totals(1, at: now).sum(.mac).total == 3)
    #expect(copy.totals(7, at: now).sum(.mac).total == 21)
    #expect(copy.totals(30, at: now).sum(.mac).total == 90)
}

@Test func nodeOnly() {
    var meter = Meter()
    let base = ["abcd1234abcd123.12,,0,0,", "tcp4 127.0.0.1:7890<->*:*,,,,"]
    _ = meter.read(base, port: 7890, tunnel: nil) { _ in nil }
    let frame = meter.read(base + [
        "tcp4 10.0.0.1:120<->8.8.8.8:443,en0,1000000,2000,",
        "tcp6 ::1.123<->2001:db8::1.14551,en0,50100,1100,",
        "tcp4 10.0.0.1:121<->8.8.8.8:14551,en0,200,100,",
        "Browser.13,,0,0,", "tcp4 127.0.0.1:111<->127.0.0.1:7890,lo0,50000,1000,"
    ], port: 7890, tunnel: nil) { _ in nil }
    #expect(frame.nodeSeen)
    #expect(frame.counts.sum(.node).total == 51500)
    #expect(frame.counts[Category(scope: .node, name: "Browser")]?.total == 51200)
    #expect(frame.counts[Category(scope: .node, name: "未归属")]?.total == 300)
    #expect(frame.counts.sum(.core).total == 1053500)
}
