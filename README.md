# NetTrace

简体中文 · [English](README.en.md)

NetTrace 是一个 macOS 菜单栏流量监视器。它在菜单栏显示肥猫云节点的实时上下行速率，点开即可查看应用排行、对端 IP 和近期用量。

## 下载与安装

支持 **macOS 14 或更新版本**，兼容 Apple 芯片与 Intel Mac。

1. 打开 [GitHub Releases](https://github.com/wnes-lab/NetTrace/releases/latest)，在 **Assets** 中下载 `NetTrace-*-universal.dmg`。
2. 打开磁盘映像，将 **NetTrace.app** 拖到 **Applications（应用程序）**。
3. 从「应用程序」打开 NetTrace，在右上角菜单栏点击 NetTrace 图标。

当前版本未经过 Apple 公证。首次打开时，如果 macOS 提示无法验证开发者，确认安装包来自上述 Releases 页面后，可前往「系统设置 → 隐私与安全性」选择「仍要打开」。[Apple 支持](https://support.apple.com/zh-cn/102445)

## 查看流量

<img src="Assets/Screenshot.png" alt="NetTrace 菜单栏面板，展示示例流量和应用排行" width="400">

截图中的端口、应用名称和流量均为示例数据。

| 视图 | 显示内容 |
| --- | --- |
| 仅节点 | 代理核心发往指定节点端口的流量，以及估算的应用用量 |
| 全部入口 | 按应用汇总流入本机代理和隧道的流量 |
| 核心外联 | 按对端 IP 汇总代理核心的外联流量 |
| 全机外联 | 按应用汇总常见物理和桥接接口的流量，含局域网 |

面板支持查看今天、近 7 天或近 30 天的用量，按实时速率或累计用量排序，并按应用或 IP 筛选。

如果「仅节点」显示未检测到节点，点齿轮，在设置中填写当前肥猫云节点的端口（默认 `14551`）。切换节点后请核对端口。使用其他代理客户端时，可以查看「全机外联」。

## 统计与隐私

- NetTrace 通过系统 `nettop` 每秒采样，只统计应用运行期间的流量。短连接和休眠期间的流量可能漏计。各视图有重叠，请分别查看。
- 节点流量按目标端口统计，同端口的直连可能计入。应用归属根据每秒的上下行流量增量估算，无法唯一匹配时显示「未归属」。统计值可能与服务商的计费流量不同。
- 应用名、对端 IP 和字节数保存在本机的 `~/Library/Application Support/NetTrace/usage.json`，最多保留 30 天。可在面板设置中清空历史。NetTrace 不上传记录、不读取请求正文，也不会修改系统代理。

## 从源码构建

需要带 Swift 6 的 Xcode。项目无第三方依赖。

```sh
make test
make build
open NetTrace.app
```

运行 `make release` 可在 `.build/release-artifacts/` 中生成通用 DMG。
