import SwiftUI

func size(_ n: Int64) -> String {
    var value = Double(n)
    for unit in ["B","KB","MB","GB","TB","PB"] {
        if value < 1000 || unit == "PB" {
            return value.formatted(.number.precision(.fractionLength(0...(value < 100 && unit != "B" ? 1 : 0)))) + " " + unit
        }
        value /= 1000
    }
    return "—"
}

@main struct NetTrace: App {
    private static let mark: NSImage = {
        guard let url = Bundle.main.url(forResource: "Trace", withExtension: "svg"),
              let image = NSImage(contentsOf: url) else {
            return NSImage(systemSymbolName: "waveform.path.ecg", accessibilityDescription: "NetTrace")!
        }
        image.size = NSSize(width: 19, height: 19)
        image.isTemplate = true
        return image
    }()
    @State private var monitor: Monitor
    init() {
        if CommandLine.arguments.contains("--probe") {
            let start = Date()
            stream { frame in
                guard let frame else { exit(1) }
                print("sockets=\(frame.sockets) apex=\(frame.apexOwner) listener=\(frame.listening) tunnel=\(tunnelName() ?? "-") ingress=\(frame.counts.sum(.proxy).total) core=\(frame.counts.sum(.core).total) mac=\(frame.counts.sum(.mac).total)")
                return Date().timeIntervalSince(start) < 6
            }
            exit(0)
        }
        _monitor = State(initialValue: Monitor())
    }
    var body: some Scene {
        MenuBarExtra {
            Panel(monitor: monitor)
        } label: {
            let active = monitor.frame.nodeSeen
            Image(nsImage: Self.mark).accessibilityLabel("NetTrace")
            Text(active ? size(monitor.frame.counts.sum(.node).total) + "/s" : "—").monospacedDigit()
        }.menuBarExtraStyle(.window)
    }
}

struct Sparkline: View {
    let points: [Bytes]
    var body: some View {
        Canvas { context, bounds in
            let peak = CGFloat(max(1, points.map { max($0.down, $0.up) }.max() ?? 0))
            for upload in [false,true] {
                var path = Path()
                let color: Color = upload ? .indigo : .teal
                let step = bounds.width / 59
                for (index, point) in points.enumerated() {
                    let p = CGPoint(x: CGFloat(60-points.count+index)*step,
                                    y: bounds.height - CGFloat(upload ? point.up : point.down)/peak*(bounds.height-2))
                    if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
                context.stroke(path, with: .color(color), lineWidth: 2)
                if !points.isEmpty {
                    path.addLine(to: CGPoint(x: bounds.width, y: bounds.height))
                    path.addLine(to: CGPoint(x: CGFloat(60-points.count)*step, y: bounds.height))
                    path.closeSubpath()
                    context.fill(path, with: .linearGradient(Gradient(colors: [color.opacity(0.36), color.opacity(0.03)]), startPoint: .zero, endPoint: CGPoint(x: 0,y: bounds.height)))
                }
            }
        }.frame(height: 54).accessibilityLabel("最近一分钟上下行速度")
    }
}

