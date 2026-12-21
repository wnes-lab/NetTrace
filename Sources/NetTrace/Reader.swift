import Foundation
import SystemConfiguration

func proxyPort() -> Int {
    let settings = SCDynamicStoreCopyProxies(nil) as? [String: Any] ?? [:]
    for scheme in ["HTTPS", "HTTP", "SOCKS"] {
        if settings[scheme+"Enable"] as? Int == 1,
           let host = settings[scheme+"Proxy"] as? String, ["localhost","127.0.0.1","::1"].contains(host),
           let port = settings[scheme+"Port"] as? Int { return port }
    }
    return 7890
}

func tunnelName() -> String? {
    var head: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&head) == 0, let head else { return nil }
    defer { freeifaddrs(head) }
    for entry in sequence(first: head, next: { $0.pointee.ifa_next }) {
        let item = entry.pointee
        guard let addr = item.ifa_addr, Int32(addr.pointee.sa_family) == AF_INET else { continue }
        let ip = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
        if ip.s_addr == inet_addr("198.18.0.1") { return String(cString: item.ifa_name) }
    }
    return nil
}

func appName(_ pid: Int32) -> String? {
    var buffer = [CChar](repeating: 0, count: 4096)
    let count = proc_pidpath(pid, &buffer, UInt32(buffer.count))
    guard count > 0 else { return nil }
    let path = String(decoding: buffer.prefix(Int(count)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    let url = URL(fileURLWithPath: path.components(separatedBy: ".app/").first ?? path)
    return url.lastPathComponent
}

func stream(_ receive: @escaping @Sendable (Frame?) -> Bool) {
    let task = Process()
    let pipe = Pipe()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/nettop")
    task.arguments = ["-n","-L","0","-s","1","-J","interface,bytes_in,bytes_out"]
    // With /dev/null stdin, nettop repeatedly wakes on EOF when launched by Finder.
    let input = Pipe()
    task.standardInput = input
    defer { withExtendedLifetime(input) {} }
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    do { try task.run() } catch { _ = receive(nil); return }
    defer { if task.isRunning { task.terminate() } }
    var pending = Data()
    var lines = [String]()
    var meter = Meter()
    while true {
        let data = pipe.fileHandleForReading.availableData
        if data.isEmpty { _ = receive(nil); return }
        pending.append(data)
        while let end = pending.firstIndex(of: 10) {
            let line = String(decoding: pending[..<end], as: UTF8.self)
            pending.removeSubrange(...end)
            if line.hasPrefix(",interface,") {
                if !lines.isEmpty {
                    let node = UserDefaults.standard.integer(forKey: "nodePort")
                    let frame = meter.read(lines, port: proxyPort(), tunnel: tunnelName(), nodePort: node > 0 ? node : 14551, nameForPID: appName)
                    if !receive(frame) { return }
                    lines.removeAll(keepingCapacity: true)
                }
            } else { lines.append(line) }
        }
    }
}
