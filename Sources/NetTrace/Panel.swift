import SwiftUI

private extension View {
    @ViewBuilder func glass(_ radius: CGFloat, interactive: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if #available(macOS 26, *) {
            glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
                .overlay {
                    shape.strokeBorder(.linearGradient(colors: [.white.opacity(0.85), .white.opacity(0.12), .white.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.9)
                        .allowsHitTesting(false)
                }
        } else {
            background(.thinMaterial, in: shape)
        }
    }
}

struct Panel: View {
    let monitor: Monitor
    @State private var scope = Scope.node
    @AppStorage("period") private var period = 1
    @State private var live = false
    @State private var query = ""
    @State private var filtering = false
    @State private var settings = false
    @Namespace private var tabs

    private var note: String {
        switch scope {
        case .node: "仅统计节点端口 · 应用按流量估算"
        case .proxy: "按来源应用统计 · 含分流直连"
        case .core: "按核心对端 IP 统计 · 含分流直连"
        case .mac: "按外联进程统计 · 含局域网"
        }
    }
    var body: some View {
        let totals = monitor.ledger.totals(period)
        let amount = totals.sum(scope)
        let rate = monitor.frame.counts.sum(scope)
        let source = live ? monitor.frame.counts : totals
        let rows = totals.keys.filter { $0.scope == scope && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) }
            .sorted {
                let a = source[$0]?.total ?? 0
                let b = source[$1]?.total ?? 0
                return a == b ? $0.name < $1.name : a > b
            }
        VStack(spacing: 15) {
            HStack(spacing: 8) {
                Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(width: 34, height: 34).accessibilityHidden(true)
                Text("NetTrace").font(.system(size: 17, weight: .semibold, design: .rounded))
                Spacer()
                Circle().fill(monitor.frame.nodeSeen ? Color.green : .orange).frame(width: 7,height: 7)
                Text(monitor.status).font(.callout).foregroundStyle(.secondary)
                Button { settings.toggle() } label: {
                    Image(systemName: "slider.horizontal.3").foregroundStyle(Color.primary).frame(width: 30, height: 30)
                }.accessibilityLabel("设置")
                    .labelStyle(.iconOnly).buttonStyle(.plain).frame(width: 30,height: 30).glass(15, interactive: true)
                    .popover(isPresented: $settings) { Options(monitor: monitor) }
            }
            HStack(spacing: 0) {
                ForEach(Scope.allCases, id: \.self) { item in
                    Button {
                        withAnimation(.snappy(duration: 0.24)) { scope = item }
                        query = ""
                    } label: {
                        Text(item == .proxy ? "全部入口" : item.rawValue)
                            .font(.system(size: 13, weight: scope == item ? .semibold : .regular))
                            .foregroundStyle(scope == item ? .primary : .secondary)
                            .frame(maxWidth: .infinity).frame(height: 32).contentShape(Capsule())
                            .background {
                                if scope == item {
                                    Capsule().fill(.white.opacity(0.23)).glass(16, interactive: true)
                                        .matchedGeometryEffect(id: "scope", in: tabs)
                                }
                            }
                    }.buttonStyle(.plain)
                }
            }.padding(3).background(.primary.opacity(0.055), in: Capsule())
            VStack(spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(scope == .node ? "肥猫云 · 节点用量" : scope.rawValue + " · 总用量")
                            .font(.callout).foregroundStyle(.secondary)
                        Text(size(amount.total)).font(.system(size: 34, weight: .semibold, design: .rounded))
                    }
                    Spacer()
                    Picker("时间",selection: $period) {
                        Text("今天").tag(1)
                        Text("近 7 天").tag(7)
                        Text("近 30 天").tag(30)
                    }.labelsHidden().fixedSize().pickerStyle(.menu)
                }
                Sparkline(points: monitor.history.map { $0.sum(scope) })
                    .background(alignment: .center) {
                        Rectangle().fill(.secondary.opacity(0.12)).frame(height: 1)
                    }
                HStack {
                    metric("下载", amount.down, rate.down, .teal, "arrow.down")
                    Divider().frame(height: 28)
                    metric("上传", amount.up, rate.up, .indigo, "arrow.up")
                }
            }.padding(17)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 23))
                .glass(23)
                .shadow(color: .indigo.opacity(0.08),radius: 10,y: 5)
            HStack(spacing: 10) {
                if filtering {
                    TextField(scope == .core ? "筛选 IP" : "筛选应用", text: $query)
                        .textFieldStyle(.roundedBorder)
                } else {
                    Text(scope == .core ? "对端地址" : scope == .node ? "应用分布 · 估算" : "应用排行")
                        .font(.headline)
                    Spacer()
                }
                Button(filtering ? "取消搜索" : "搜索", systemImage: filtering ? "xmark.circle.fill" : "magnifyingglass") {
                    filtering.toggle()
                    query = ""
                }.buttonStyle(.plain).labelStyle(.iconOnly)
                Picker("排序", selection: $live) {
                    Text("累计").tag(false)
                    Text("实时").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width: 112)
            }.frame(height: 24)
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(rows, id: \.self) { key in
                        UsageRow(key: key, used: totals[key] ?? Bytes(), speed: monitor.frame.counts[key] ?? Bytes(),
                                 total: amount.total, live: live)
                    }
                }.padding(.trailing, 5)
            }.frame(height: 202).overlay {
                if rows.isEmpty {
                    VStack(spacing: 9) {
                        Image(systemName: "waveform").font(.title)
                        Text(!query.isEmpty ? "没有匹配项" : scope == .node && !monitor.frame.nodeSeen ? "未检测到节点，请在设置中核对端口" : "正在等待流量…")
                    }.foregroundStyle(.secondary)
                }
            }
            HStack {
                Text(monitor.saveError ? "本地记录保存失败" : note).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("退出", systemImage: "power") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q").labelStyle(.iconOnly).buttonStyle(.plain).help("退出 NetTrace")
            }
        }.monospacedDigit().padding(18).frame(width: 400)
            .background {
                ZStack {
                    RadialGradient(colors: [.teal.opacity(0.25),.clear],center: .topLeading,startRadius: 0,endRadius: 340)
                    RadialGradient(colors: [.indigo.opacity(0.21),.clear],center: UnitPoint(x: 1,y: 0.37),startRadius: 0,endRadius: 280)
                }.ignoresSafeArea()
            }
    }
    private func metric(_ name: String, _ bytes: Int64, _ speed: Int64, _ color: Color, _ symbol: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: symbol).font(.headline).foregroundStyle(.white)
                .frame(width: 28,height: 28).background(color.gradient, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(size(speed)+"/s").font(.system(size: 15,weight: .semibold, design: .rounded))
                Text(name + "  " + size(bytes)).font(.caption).foregroundStyle(.secondary)
            }
        }.frame(maxWidth: .infinity)
    }
}

private struct UsageRow: View {
    let key: Category
    let used: Bytes
    let speed: Bytes
    let total: Int64
    let live: Bool
    @State private var icon: NSImage?
    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable()
                } else {
                    Image(systemName: key.scope == .core ? "globe" : key.name == "未归属" ? "questionmark.circle" : "app.dashed")
                        .font(.title2).foregroundStyle(.secondary)
                }
            }.frame(width: 28,height: 28)
            VStack(spacing: 6) {
                HStack {
                    Text(key.name).lineLimit(1).truncationMode(.middle).fontWeight(.medium)
                    Spacer()
                    Text(live ? size(used.total) : size(speed.total)+"/s").font(.caption).foregroundStyle(.secondary)
                    Text(live ? size(speed.total)+"/s" : size(used.total)).fontWeight(.semibold)
                        .frame(minWidth: 74,alignment: .trailing)
                }
                GeometryReader { geo in
                    let scale = geo.size.width / CGFloat(max(1,total))
                    HStack(spacing: 0) {
                        Color.teal.frame(width: scale * CGFloat(used.down))
                        Color.indigo.frame(width: scale * CGFloat(used.up))
                    }
                }.frame(height: 4).background(.primary.opacity(0.075)).clipShape(Capsule())
            }
        }.help("\(key.name)  ↓ \(size(used.down))  ↑ \(size(used.up))")
            .onAppear {
                guard key.scope != .core, icon == nil else { return }
                icon = NSWorkspace.shared.runningApplications.first {
                    $0.bundleURL?.deletingPathExtension().lastPathComponent == key.name || $0.localizedName == key.name
                }?.icon
            }
    }
}

private struct Options: View {
    let monitor: Monitor
    @AppStorage("nodePort") private var port = 14551
    @State private var input = ""
    @State private var clearing = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("肥猫云节点端口").font(.headline)
            HStack {
                TextField("端口", text: $input)
                Button("应用") {
                    if let value = UInt16(input), value > 0 { port = Int(value) }
                }.disabled((UInt16(input) ?? 0) == 0 || input == String(port))
            }.onAppear { input = String(port) }
            Text("仅统计核心发往该端口的流量。切换节点后请核对端口。端口相同的直连可能混入，其他端口的节点会漏计。更改只影响后续统计。")
            Text("应用归属按每秒上下行增量匹配，可能误判。短连接可能漏计。各视图有重叠，请勿相加。")
            Divider()
            Button("清空本地历史", role: .destructive) { clearing = true }
                .confirmationDialog("清空所有视图的本地统计？", isPresented: $clearing, titleVisibility: .visible) {
                    Button("清空", role: .destructive) { monitor.clear() }
                    Button("取消", role: .cancel) {}
                }
        }.font(.callout).fixedSize(horizontal: false, vertical: true).padding(18).frame(width: 290)
    }
}
