# NetTrace

[简体中文](README.md) · English

NetTrace is a macOS menu bar traffic monitor. It shows live upload and download rates for your Feimaoyun (肥猫云) proxy node. Click the menu bar icon to see traffic by application, remote IP address, and date. The app interface is in Simplified Chinese.

## Download and install

Requires **macOS 14 or later**. The universal build supports both Apple silicon and Intel Macs.

1. Open [GitHub Releases](https://github.com/wnes-lab/NetTrace/releases/latest) and download `NetTrace-*-universal.dmg` under **Assets**.
2. Open the disk image and drag **NetTrace.app** into **Applications**.
3. Launch NetTrace from **Applications**, then click its icon in the menu bar.

This release is not notarized by Apple. If macOS says it cannot verify the developer, confirm you downloaded the app from the Releases page above, then go to **System Settings → Privacy & Security** and select **Open Anyway**. [Apple Support](https://support.apple.com/en-us/102445)

## Traffic views

<img src="Assets/Screenshot.png" alt="NetTrace menu bar panel showing sample traffic and app rankings" width="400">

The screenshot uses a sample port, app names, and traffic data.

| View | What it shows |
| --- | --- |
| Node only (仅节点) | Traffic from the proxy core to the configured node port, with estimated per-app totals |
| Proxy ingress (全部入口) | Traffic entering the local proxy or tunnel, grouped by app |
| Core outbound (核心外联) | Outbound traffic from the proxy core, grouped by remote IP |
| Mac outbound (全机外联) | Traffic on common physical and bridged interfaces, including LAN traffic, grouped by app |

View totals for today, the last 7 days, or the last 30 days. You can sort by current rate or total usage and filter by app or IP.

If NetTrace cannot detect your Feimaoyun node, click the gear icon and enter the current node port in settings. The default is `14551`. Check the port after switching nodes. For other proxy clients, use the Mac outbound view.

## Measurement and privacy

- NetTrace samples the system's `nettop` output once per second while the app is running. It can miss short connections or activity during sleep. The views overlap, so use each total separately.
- Node traffic is matched by destination port. Direct connections to the same port can be included. Per-app attribution is estimated by matching upload and download deltas. Connections without a unique match are shown as unattributed. Totals may differ from your provider's billing figures.
- NetTrace keeps app names, remote IP addresses, and byte counts in `~/Library/Application Support/NetTrace/usage.json` for up to 30 days. You can clear this history in settings. NetTrace keeps records on your Mac, leaves your proxy settings alone, and does not read request bodies.

## Build from source

Requires Xcode with Swift 6. There are no third-party dependencies.

```sh
make test
make build
open NetTrace.app
```

Run `make release` to build a universal DMG in `.build/release-artifacts/`.
