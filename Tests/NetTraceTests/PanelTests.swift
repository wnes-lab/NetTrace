import SwiftUI
import Testing
@testable import NetTrace

@Test @MainActor func panelLayout() throws {
    _ = NSApplication.shared
    let monitor = Monitor(preview: true)
    monitor.status = "节点 · 8443"
    monitor.frame.nodeSeen = true
    let apps = ["浏览器", "视频播放器", "文件同步", "未归属", "邮件", "即时通讯"]
    for (index, name) in apps.enumerated() {
        let key = Category(scope: .node, name: name)
        monitor.ledger.record([key: Bytes(down: 630000000 >> index, up: 48000000 >> index)], at: Date())
        monitor.frame.counts[key] = Bytes(down: 810000 >> index, up: 67000 >> index)
        if index == 0 {
            monitor.history = (0..<60).map { i in
                [key: Bytes(down: Int64(50000 + 900000 * pow(sin(Double(i)*0.2), 6)), up: Int64(250000 * abs(cos(Double(i)*0.45))))]
            }
        }
    }
    let snapshotPath = ProcessInfo.processInfo.environment["NETTRACE_SNAPSHOT"]
    if snapshotPath != nil {
        let icon = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appending(path: "../../Assets/Preview.png")
            .standardizedFileURL
        NSApplication.shared.applicationIconImage = NSImage(contentsOf: icon)
    }
    let host = NSHostingView(rootView: Panel(monitor: monitor).background(Color(nsColor: .windowBackgroundColor)))
    let size = host.fittingSize
    #expect(size.width == 400 && size.height < 700)
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    if let target = snapshotPath {
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: target))
    }
}
