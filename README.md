<div align="center">
  <br>
  <img src="./PreviewIcon.png?v=2" alt="App Icon" width="150">
  <br>
  <h1>Gestalt</h1>
  <p>精简版 iOS / iPadOS MobileGestalt 配置工具</p>
  <p>支持 iOS / iPadOS 27.0 – 27.2.1 / 27.3 beta 1</p>
</div>

---

> [!WARNING]
> 苹果已于 **iOS / iPadOS 27.3 beta 2** 正式封堵 `worse_query` 沙盒漏洞——升级后将无法读写 `MobileGestalt`，已生效的修改会被系统重置。**最高仅支持至 27.3 beta 1**，建议停留在 **iOS 27.2.1** 并关闭系统自动更新。

## 简介

**Gestalt** 精简自 [Kianuni/Erosion-CN](https://github.com/Kianuni/Erosion-CN)（源自 [jailbreakdotparty/Erosion](https://github.com/jailbreakdotparty/Erosion)），只保留 MobileGestalt 相关功能：真机生效核验、国行底层限制解除、地区与功能准入，以及原厂安全备份。

- **真机生效核验**：主页实时读取本机 `MobileGestalt` 生效值，与原厂备份、当前配置三源同屏对比；显示本机型号、型号名称与系统版本。
- **国行底层限制解除**：解除国行底层限制、「无线局域网」显示为「Wi-Fi」。
- **地区与功能准入**：Apple 智能激活四要素体检与一键配齐、更改地区（目标地区：美国 / 日本 / 台湾 / 香港 / 新加坡 / 英国 / 德国）、修改模式、监管型号。
- **写入安全**：原位覆盖写入（`pwrite` + `F_FULLFSYNC`），保留系统文件 Inode 与属主；应用前逐项预览变更，写后全量读回校验，不一致自动回滚。
- **原厂双备份 + 一键恢复**：沙盒与系统金库双重 `SHA-256` 备份，卸载重装不丢，可一键还原原机出厂参数。

## 系统兼容性

> [!IMPORTANT]
> 操作前请务必通过电脑完整备份设备重要数据！修改系统底层配置存在潜在风险，仅供学习研究，请仅在本人持有的设备上使用并自行承担风险。

- **iOS / iPadOS 27.0 – 27.2.1**、**27.3 beta 1**：完整支持。
- **iOS / iPadOS 27.3 beta 2 及以上**：`worse_query` 已被封堵，无法使用。

## 安装

1. 在本仓库 **Actions → Build IPA → Run workflow** 构建，下载未签名 IPA（`Gestalt_v1.0.0.ipa`）。
2. 使用 SideStore / AltStore / LiveContainer / Feather 等工具自签安装；升级时直接覆盖安装。

## 使用

1. 打开 **Gestalt**，在主页确认本机型号与系统版本，以及各模块的真机生效状态。
2. 在 **Gestalt** 页按需修改开关，点击右上角「应用」，在变更对比预览中核对后确认写入；涉及地区或底层缓存修改时，写入后请手动重启一次设备。
3. 需要恢复时，在「设置 → 原厂安全备份」一键还原原机出厂参数，重启后生效。

## 版本

- 当前版本：**v1.0.0（Build 1）**，Bundle ID `com.ucuw.Gestalt`，显示名 **Gestalt**。

## 许可

GPLv3，详见 [LICENSE](./LICENSE)。
