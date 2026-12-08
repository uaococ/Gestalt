<div align="center">
  <br>
  <img src="./PreviewIcon.png?v=2" alt="App Icon" width="150">
  <br>
  <h1>Gestalt</h1>
  <p>iOS / iPadOS MobileGestalt 配置工具</p>
  <p>支持 iOS / iPadOS 27.0 – 27.2.1 / 27.3 beta 1</p>
</div>

---

> [!WARNING]
> 苹果已于 **iOS / iPadOS 27.3 beta 2** 正式封堵 `worse_query` 沙盒漏洞——升级后将无法读写 `MobileGestalt`，已生效的修改会被系统重置。**最高仅支持至 27.3 beta 1**，建议停留在 **iOS 27.2.1** 并关闭系统自动更新。

## 简介

**Gestalt** 是 iOS / iPadOS 的 MobileGestalt 配置工具，单页操作：

- **更改地区代码**：选择更改地区美国 / 日本 / 台湾 / 香港 / 新加坡 / 英国 / 德国，可只改地区代码，也可同时改销售地区与监管型号。
- **国行底层**：解除国行设备 eSIM 限制、「无线局域网」显示为「Wi-Fi」。
- **写入安全**：点「应用」先弹确认框列出本次更改，确认后原位写入（`pwrite` + `F_FULLFSYNC`）并读回校验，注销设备后生效；若注销后未生效，请手动重启一次手机。
- **双备份 + 一键恢复**：沙盒与系统金库双重 `SHA-256` 备份，卸载重装不丢，可一键恢复原始配置。

## 系统兼容性

> [!IMPORTANT]
> 操作前请务必通过电脑完整备份设备重要数据！修改系统底层配置存在潜在风险，仅供学习研究，请仅在本人持有的设备上使用并自行承担风险。

- **iOS / iPadOS 27.0 – 27.2.1**、**27.3 beta 1**：完整支持。
- **iOS / iPadOS 27.3 beta 2 及以上**：`worse_query` 已被封堵，无法使用。

## 安装

1. 在本仓库 **Releases** 下载未签名 IPA（`Gestalt_v1.0.0.ipa`），或在 **Actions → Build IPA → Run workflow** 自行构建。
2. 使用 SideStore / AltStore / LiveContainer 等工具自签安装；升级时直接覆盖安装。

订阅源（AltStore / SideStore / LiveContainer）：`https://raw.githubusercontent.com/uaococ/Gestalt/main/apps.json`

## 使用

1. 打开 **Gestalt**，按需修改开关，点击右上角「应用」。
2. 在确认框中核对本次更改内容，点「确认注销」写入并注销设备。
3. 需要恢复时，点「一键恢复原始配置」，注销后生效。

## 版本

- 当前版本：**v1.0.0（Build 1）**，Bundle ID `com.uaococ.Gestalt`，显示名 **Gestalt**。

## 许可

GPLv3，详见 [LICENSE](./LICENSE)。
