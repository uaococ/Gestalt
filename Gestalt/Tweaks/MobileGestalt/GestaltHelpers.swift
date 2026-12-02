//
//  mg.swift
//  mond
//
//  Created by ruter on 16.07.26.
//

import Foundation
import CoreFoundation
import CryptoKit
import Darwin
import MachO
import UIKit

struct MGDiffItem: Identifiable {
    let id: String
    let label: String
    let keyPath: String
    let beforeText: String
    let afterText: String
}

func mgValidatePlistData(_ data: Data) -> (Bool, String) {
    guard data.count > 256 else {
        return (false, L("待写入的 MobileGestalt 数据过小（\(data.count) 字节），已拦截写入。"))
    }
    guard let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
          let dict = obj as? NSDictionary else {
        return (false, L("待写入的数据不是合法的 Plist 字典，已拦截写入。"))
    }
    guard let cacheExtra = dict["CacheExtra"] as? NSDictionary, cacheExtra.count > 0 else {
        return (false, L("待写入的 Plist 缺少有效的 CacheExtra 字典，已拦截写入。"))
    }
    guard let cacheData = dict["CacheData"] as? Data, !cacheData.isEmpty else {
        return (false, L("待写入的 Plist 缺少有效的 CacheData 二进制段，已拦截写入。"))
    }
    return (true, "ok")
}

func mgPlistValuesEqual(_ lhs: Any?, _ rhs: Any?) -> Bool {
    switch (lhs, rhs) {
    case (nil, nil):
        return true
    case (nil, _), (_, nil):
        return false
    case (let a?, let b?):
        if let numA = a as? NSNumber, let numB = b as? NSNumber {
            let isBoolA = CFGetTypeID(numA) == CFBooleanGetTypeID()
            let isBoolB = CFGetTypeID(numB) == CFBooleanGetTypeID()
            if isBoolA != isBoolB { return false }
            if isBoolA { return numA.boolValue == numB.boolValue }
            let isFloatA = CFNumberIsFloatType(numA)
            let isFloatB = CFNumberIsFloatType(numB)
            if isFloatA != isFloatB { return false }
            return isFloatA ? (numA.doubleValue == numB.doubleValue) : (numA.stringValue == numB.stringValue)
        }
        if let strA = a as? String, let strB = b as? String { return strA == strB }
        if let dataA = a as? Data, let dataB = b as? Data { return dataA == dataB }
        if let dateA = a as? Date, let dateB = b as? Date { return dateA == dateB }
        if let arrA = a as? NSArray, let arrB = b as? NSArray {
            guard arrA.count == arrB.count else { return false }
            for idx in 0..<arrA.count where !mgPlistValuesEqual(arrA[idx], arrB[idx]) {
                return false
            }
            return true
        }
        if let dictA = a as? NSDictionary, let dictB = b as? NSDictionary {
            guard dictA.count == dictB.count else { return false }
            for (k, valA) in dictA {
                guard let keyStr = k as? String else { return dictA.isEqual(to: dictB as? [AnyHashable: Any] ?? [:]) }
                if !mgPlistValuesEqual(valA, dictB[keyStr]) { return false }
            }
            return true
        }
        return (a as AnyObject).isEqual(b)
    }
}

func mgFormatValue(_ val: Any?) -> String {
    guard let val else { return L("（不存在 / 已移除）") }
    if let num = val as? NSNumber {
        if CFGetTypeID(num) == CFBooleanGetTypeID() {
            return num.boolValue ? "true" : "false"
        }
        if CFNumberIsFloatType(num) {
            return "\(num.doubleValue) (Float)"
        }
        return num.stringValue
    }
    if let str = val as? String { return str.isEmpty ? "\"\"" : str }
    if let data = val as? Data { return L("<Data: \(data.count) 字节>") }
    if let arr = val as? NSArray {
        let items = arr.map { mgFormatValue($0) }.joined(separator: ", ")
        return "[\(items)]"
    }
    if let dict = val as? NSDictionary { return L("<Dict: \(dict.count) 项>") }
    return String(describing: val)
}

func mgKeyDisplayName(_ key: String) -> String {
    let names: [String: String] = [
        MGKey.regionCode: L("地区代码 (RegionCode)"),
        MGKey.regionInfo: L("销售地区 (RegionInfo)"),
        MGKey.regionSysconfig: L("销售地区 (RegionInfoFromSysconfig)"),
        MGKey.regModelNumber: L("监管型号 (RegulatoryModelNumber)"),
        MGKey.appIntell: L("Apple智能"),
        MGKey.photosCleanUp: L("相册“消除”功能 (Photos Clean Up)"),
        MGKey.handwritingSynth: L("备忘录手写体合成 (Handwriting Synthesis)"),
        MGKey.audioIntell: L("iOS 27 音频智能 (Audio Intelligence)"),
        MGKey.personalTranslator: L("个人实时翻译 (Personal Translator)"),
        MGKey.audioMix: L("相册与相机混音 (Audio Mix)"),
        MGKey.spatialAudioRec: L("空间音频录制 (spatial-audio-recording)"),
        MGKey.spatialFaceTimeAudio: L("FaceTime 空间音频 (spatial-facetime-audio)"),
        MGKey.responsiveShutter: L("按下快门瞬间抓拍 (ResponsiveShutter)"),
        MGKey.hypertensionNotif: L("健康高血压趋势评估 (HypertensionNotifications)"),
        MGCacheDataLayout.greenTeaKey: L("国行设备标记 (green-tea)"),
        MGCacheDataLayout.notGreenTeaKey: L("非国行标记 (not-green-tea)"),
        MGCacheDataLayout.wapiKey: L("无线局域网显示标记 (wapi)"),
        MGKey.liquidGlassLowPower: L("液态玻璃低功耗渲染"),
        MGKey.island: L("灵动岛特性"),
        MGKey.AOD: L("全天候显示 (AOD)"),
        MGKey.AOTime: L("全天候显示时间"),
        MGKey.AODVibrancy: L("AOD 鲜艳度"),
        MGKey.chargeLim: L("80% 充电上限"),
        MGKey.bootChime: L("开关机提示音"),
        MGKey.intInstall: L("Apple 内部安装模式"),
        MGKey.intBuild: L("内部版本标识"),
        MGKey.srd: L("安全研究设备 (SRD)"),
        MGKey.prodType: L("机型标识符 (ProductType)"),
        MGKey.modelNameOuter1: L("设备产品名称"),
        MGKey.modelNameOuter2: L("设备市场名称"),
        MGKey.crashDet: L("车祸检测"),
        MGKey.pwm: L("PWM 调光开关"),
        MGKey.appPencil: L("Apple Pencil 支持"),
        MGKey.camButton: L("相机控制按键"),
        MGKey.grapPefr: L("图形性能等级"),
        MGKey.actButton: L("操作按钮"),
        MGKey.tapToWake: L("轻点唤醒"),
        MGKey.stageMgr: L("台前调度"),
        MGKey.shutterRelaxation: L("[测试] 地区相机快门音豁免"),
        MGKey.shutterKeyboardMutePreserve: L("[测试] 键盘静音保留强制快门音"),
        MGKey.shutterLegacyMutePreserve: L("[测试] 旧机型保留强制快门音"),
        MGKey.concurrentHPLPMics: L("[测试] 高低功耗双麦并发拾音"),
        MGKey.photosLocalLight: L("[测试] 相册局部光效重绘"),
        MGKey.toneMapping: L("[测试] 动态色调映射"),
        MGKey.hdrDeferredProcessing: L("[测试] HDR 深度延迟渲染"),
        MGKey.spatialOverCapture: L("[测试] 超取景框空间捕获"),
        MGKey.stereoAudioRec: L("[测试] 立体声视频拾音"),
        MGKey.p3VideoRec: L("[测试] P3 广色域视频录制"),
        MGKey.touchSensitiveCamControl: L("[测试] 电容触敏相机控制"),
        MGKey.hardwareDetents: L("[测试] 物理触感档位阻尼"),
        MGKey.cameraHaptics: L("[测试] 相机微幅触觉反馈"),
        MGKey.legacyBatteryInfo: L("[测试] 旧机型电池循环与日期显示"),
        MGKey.legacyDynamicEndOfCharge: L("[测试] 旧机型智能充电截止"),
        MGKey.highLuminanceAOD: L("[测试] 户外高亮全天候显示"),
        MGKey.aodFlipbook: L("[测试] AOD 低功耗翻页帧缓冲"),
        MGKey.carPlay2: L("[测试] CarPlay Ultra 新一代车载"),
        MGKey.touchDelivery120Hz: L("[测试] 120Hz 触控采样投递"),
        MGKey.hearingAidEQ: L("[测试] 临床助听器音频均衡"),
        MGKey.hearingAidLE: L("[测试] 助听器低功耗音频"),
        MGKey.hearingAidPowerRed: L("[测试] 助听器降功耗模式"),
        MGKey.breathingDisturbances: L("[测试] 睡眠呼吸暂停风险检测"),
        MGKey.usBloodOxygen: L("[测试] 美版血氧软件限制开关"),
        MGKey.workoutUltra: L("[测试] 户外极限运动模式"),
        MGKey.timeInDaylight: L("[测试] 日光照射时长监测"),
        MGKey.siriHub: L("[测试] 端侧 Siri Hub 意图路由"),
        MGKey.onDeviceSiri: L("[测试] 离线端侧 Siri 能力"),
        MGKey.modelPruning: L("[测试] 端侧指令模型动态剪枝"),
        "uKc7FPnEO++lVhHWHFlGbQ": L("iPad 设备模式"),
        "mG0AnH/Vy1veoqoLRAIgTA": L("多任务浮动应用"),
        "UCG5MkVahJxG1YULbbd5Bg": L("多任务侧拉覆盖"),
        "ZYqko/XM5zD3XBfN5RmaXA": L("多任务固定分屏"),
        "nVh/gwNpy7Jv1NOk00CMrw": L("多任务画中画"),
        "ArtworkDeviceSubType": L("屏幕子类型 (Subtype)"),
        "ArtworkDeviceProductDescription": L("自定义机型名称")
    ]
    return names[key] ?? key
}

func mgComputeDiff(from beforeDict: NSDictionary, to afterDict: NSDictionary) -> [MGDiffItem] {
    var items: [MGDiffItem] = []

    let beforeCacheData = beforeDict["CacheData"] as? Data
    let afterCacheData = afterDict["CacheData"] as? Data
    if beforeCacheData != afterCacheData {
        let slotDiffs = MGCacheDataCoordinator.shared.diffDetails(from: beforeDict, to: afterDict)
        if !slotDiffs.isEmpty {
            for d in slotDiffs {
                items.append(MGDiffItem(
                    id: d.id,
                    label: d.label,
                    keyPath: d.keyPath,
                    beforeText: d.beforeText,
                    afterText: d.afterText
                ))
            }
        } else {
            items.append(MGDiffItem(
                id: "root.CacheData",
                label: L("底层二进制缓存 (CacheData)"),
                keyPath: "CacheData",
                beforeText: mgFormatValue(beforeCacheData),
                afterText: mgFormatValue(afterCacheData)
            ))
        }
    }

    let beforeExtra = beforeDict["CacheExtra"] as? NSDictionary ?? [:]
    let afterExtra = afterDict["CacheExtra"] as? NSDictionary ?? [:]
    var allKeys = Set<String>()
    for k in beforeExtra.allKeys { if let s = k as? String { allKeys.insert(s) } }
    for k in afterExtra.allKeys { if let s = k as? String { allKeys.insert(s) } }

    for key in allKeys.sorted() {
        let oldVal = beforeExtra[key]
        let newVal = afterExtra[key]
        if mgPlistValuesEqual(oldVal, newVal) { continue }

        if key == MGKey.artwork,
           let oldArt = oldVal as? NSDictionary,
           let newArt = newVal as? NSDictionary {
            var artKeys = Set<String>()
            for k in oldArt.allKeys { if let s = k as? String { artKeys.insert(s) } }
            for k in newArt.allKeys { if let s = k as? String { artKeys.insert(s) } }
            for aKey in artKeys.sorted() {
                if !mgPlistValuesEqual(oldArt[aKey], newArt[aKey]) {
                    items.append(MGDiffItem(
                        id: "Artwork.\(aKey)",
                        label: mgKeyDisplayName(aKey),
                        keyPath: "\(MGKey.artwork) → \(aKey)",
                        beforeText: mgFormatValue(oldArt[aKey]),
                        afterText: mgFormatValue(newArt[aKey])
                    ))
                }
            }
            continue
        }

        items.append(MGDiffItem(
            id: "CacheExtra.\(key)",
            label: mgKeyDisplayName(key),
            keyPath: key,
            beforeText: mgFormatValue(oldVal),
            afterText: mgFormatValue(newVal)
        ))
    }

    return items
}

func mgExcludeFromCloudBackup(_ url: URL) {
    var target = url
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? target.setResourceValues(values)
}

func mgComputeSHA256Hex(_ data: Data) -> String {
    let digest = SHA256.hash(data: data)
    return digest.map { String(format: "%02x", $0) }.joined()
}

enum MGFactoryRestoreOutcome {
    case restoredSuccessfully(details: String)
    case blockedNeedsCleanRebuild(title: String, reason: String)
    case failed(reason: String)
}

func mgSyncSystemVaultBackup(_ data: Data, hexDigest: String) {
    let vaultDir = MGURL.systemVaultGestaltURL.deletingLastPathComponent()
    if !FileManager.default.isWritableFile(atPath: vaultDir.path) {
        _ = wq.grantAccess(path: vaultDir.path)
    }
    guard FileManager.default.isWritableFile(atPath: vaultDir.path) else { return }
    do {
        try data.write(to: MGURL.systemVaultGestaltURL, options: .atomic)
        mgExcludeFromCloudBackup(MGURL.systemVaultGestaltURL)
        try Data(hexDigest.utf8).write(to: MGURL.systemVaultSHA256URL, options: .atomic)
        mgExcludeFromCloudBackup(MGURL.systemVaultSHA256URL)
    } catch {
        print("(mg-vault) sync system vault failed: \(error.localizedDescription)")
    }
}

func mgSaveOriginalBackupWithDigest(_ data: Data) throws {
    let hex = mgComputeSHA256Hex(data)
    try data.write(to: MGURL.savedGestaltURL, options: .atomic)
    mgExcludeFromCloudBackup(MGURL.savedGestaltURL)
    try Data(hex.utf8).write(to: MGURL.savedGestaltSHA256URL, options: .atomic)
    mgExcludeFromCloudBackup(MGURL.savedGestaltSHA256URL)
    mgSyncSystemVaultBackup(data, hexDigest: hex)
}

func mgVerifyBackupFileIntegrity(plistURL: URL, sha256URL: URL, requireDigestFile: Bool = false) -> (Bool, String) {
    guard let data = try? Data(contentsOf: plistURL), !data.isEmpty else {
        return (false, L("找不到或无法读取备份文件 \(plistURL.lastPathComponent)！"))
    }
    let check = mgValidatePlistData(data)
    guard check.0 else {
        return (false, L("备份文件结构已损坏：\(check.1)"))
    }
    if FileManager.default.fileExists(atPath: sha256URL.path),
       let savedHexData = try? Data(contentsOf: sha256URL),
       let savedHex = String(data: savedHexData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
       savedHex.count == 64 {
        let actualHex = mgComputeSHA256Hex(data)
        if actualHex.caseInsensitiveCompare(savedHex) != .orderedSame {
            let expectedPrefix = String(savedHex.prefix(12))
            let actualPrefix = String(actualHex.prefix(12))
            return (false, L("备份文件 SHA-256 完整性摘要校验未通过（预期 \(expectedPrefix)...，实际 \(actualPrefix)...），可能已被篡改或损坏！"))
        }
    } else if requireDigestFile {
        return (false, L("缺少对应的 SHA-256 完整性校验文件！"))
    }
    return (true, "ok")
}

func mgVerifyOriginalBackupIntegrity() -> (Bool, String) {
    return mgVerifyBackupFileIntegrity(plistURL: MGURL.savedGestaltURL, sha256URL: MGURL.savedGestaltSHA256URL)
}

func mgHasSyncedSystemVault() -> Bool {
    return mgVerifyBackupFileIntegrity(
        plistURL: MGURL.systemVaultGestaltURL,
        sha256URL: MGURL.systemVaultSHA256URL,
        requireDigestFile: true
    ).0
}

func mgDetectSuspectedThirdPartyModification(in dict: NSDictionary) -> String? {
    let extra = dict["CacheExtra"] as? NSDictionary ?? [:]
    let kernelMachine = machineName()
    if let plistProd = extra[MGKey.prodType] as? String,
       !plistProd.isEmpty,
       !kernelMachine.isEmpty,
       plistProd != kernelMachine {
        return L("检测到机型标识符 (\(plistProd)) 与内核真实硬件型号 (\(kernelMachine)) 不符（可能曾开启机型伪装）")
    }
    if (extra[MGKey.intInstall] as? NSNumber)?.intValue == 1 || (extra[MGKey.intBuild] as? NSNumber)?.intValue == 1 {
        return L("检测到内部安装模式 (InternalInstall / InternalBuild) 处于开启状态（说明安装本应用前设备曾被其他工具修改，与 Apple 智能互斥；现在你可直接关闭对应开关清除该残留）")
    }
    let regCode = extra[MGKey.regionCode] as? String ?? ""
    if regCode == "LL",
       case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: dict, checkWapiSlot: true),
       let wOff = layout.wapiOffset,
       data[wOff] == 1 {
        return L("检测到销售地区已处于美版 (LL)，但底层仍带有国行硬件独有的 WAPI 标记（说明安装本应用前设备已改过地区）")
    }
    return nil
}

/// Ensures `OriginalGestalt.plist` exists cleanly:
/// - Recovers true factory backup from SystemGroup vault across sideload app uninstall/reinstall;
/// - Mirrors valid local backup into SystemGroup vault if missing;
/// - Warns if first-ever install encounters an already-modified system plist.
func mgEnsureOriginalBackupWithVault(liveData: Data) throws -> (recoveredFromVault: Bool, suspectedDirtyWarning: String?) {
    let liveDict = (try? PropertyListSerialization.propertyList(from: liveData, options: [], format: nil) as? NSDictionary) ?? [:]
    let liveBuild = liveDict["CacheVersion"] as? String ?? ""
    let liveUUID = liveDict["CacheUUID"] as? String ?? ""
    let kernelHW = machineName()

    let fm = FileManager.default
    if fm.fileExists(atPath: MGURL.savedGestaltURL.path) {
        if !fm.fileExists(atPath: MGURL.savedGestaltSHA256URL.path),
           let existingOgData = try? Data(contentsOf: MGURL.savedGestaltURL),
           mgValidatePlistData(existingOgData).0 {
            let hex = mgComputeSHA256Hex(existingOgData)
            try? Data(hex.utf8).write(to: MGURL.savedGestaltSHA256URL, options: .atomic)
            mgExcludeFromCloudBackup(MGURL.savedGestaltSHA256URL)
        }
        mgExcludeFromCloudBackup(MGURL.savedGestaltURL)

        // Sync to SystemGroup vault if vault is missing or outdated while local backup matches live OS build
        if mgVerifyOriginalBackupIntegrity().0,
           let localData = try? Data(contentsOf: MGURL.savedGestaltURL),
           let localDict = NSDictionary(contentsOf: MGURL.savedGestaltURL) {
            let localBuild = localDict["CacheVersion"] as? String ?? ""
            let vaultValid = mgHasSyncedSystemVault()
            let vaultBuild = (NSDictionary(contentsOf: MGURL.systemVaultGestaltURL)?["CacheVersion"] as? String) ?? ""
            if !vaultValid || (!localBuild.isEmpty && localBuild == liveBuild && vaultBuild != liveBuild) {
                mgSyncSystemVaultBackup(localData, hexDigest: mgComputeSHA256Hex(localData))
            }
        }
        return (false, nil)
    }

    // Documents/OriginalGestalt.plist is missing (first install OR sideload uninstall+reinstall):
    // Try recovering from SystemGroup vault first!
    let vaultDir = MGURL.systemVaultGestaltURL.deletingLastPathComponent()
    if !fm.isReadableFile(atPath: vaultDir.path) {
        _ = wq.grantAccess(path: vaultDir.path)
    }
    if mgHasSyncedSystemVault(),
       let vaultData = try? Data(contentsOf: MGURL.systemVaultGestaltURL),
       let vaultDict = try? PropertyListSerialization.propertyList(from: vaultData, options: [], format: nil) as? NSDictionary {
        let vaultBuild = vaultDict["CacheVersion"] as? String ?? ""
        let vaultUUID = vaultDict["CacheUUID"] as? String ?? ""
        let vaultExtra = vaultDict["CacheExtra"] as? NSDictionary
        let vaultProd = vaultExtra?[MGKey.prodType] as? String ?? ""
        let vaultLen = (vaultDict["CacheData"] as? Data)?.count ?? 0
        let liveLen = (liveDict["CacheData"] as? Data)?.count ?? 0

        let hwMatches = vaultProd.isEmpty || kernelHW.isEmpty || vaultProd == kernelHW
        let buildMatches = !vaultBuild.isEmpty && vaultBuild == liveBuild
        let uuidMatches = !vaultUUID.isEmpty && vaultUUID.caseInsensitiveCompare(liveUUID) == .orderedSame
        let lenMatches = vaultLen > 0 && vaultLen == liveLen

        if hwMatches && buildMatches && uuidMatches && lenMatches {
            let hex = mgComputeSHA256Hex(vaultData)
            try vaultData.write(to: MGURL.savedGestaltURL, options: .atomic)
            mgExcludeFromCloudBackup(MGURL.savedGestaltURL)
            try Data(hex.utf8).write(to: MGURL.savedGestaltSHA256URL, options: .atomic)
            mgExcludeFromCloudBackup(MGURL.savedGestaltSHA256URL)
            print(L("[*] (mg-vault) 检测到应用重装，已从系统安全金库无损找回备份 (\(vaultBuild))！"))
            return (true, nil)
        }
    }

    // True first-ever backup on this OS build: inspect whether system plist was already modified by another tool
    let dirtyReason = mgDetectSuspectedThirdPartyModification(in: liveDict)
    try mgSaveOriginalBackupWithDigest(liveData)
    return (false, dirtyReason)
}

func mgImportExternalOriginalBackup(from externalURL: URL) -> Result<String, Error> {
    let scoped = externalURL.startAccessingSecurityScopedResource()
    defer {
        if scoped { externalURL.stopAccessingSecurityScopedResource() }
    }
    do {
        let data = try Data(contentsOf: externalURL)
        let preCheck = mgValidatePlistData(data)
        guard preCheck.0,
              let importedDict = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? NSDictionary else {
            throw NSError(domain: "Gestalt.MGImport", code: 1, userInfo: [NSLocalizedDescriptionKey: preCheck.1])
        }

        let impExtra = importedDict["CacheExtra"] as? NSDictionary
        let impProd = impExtra?[MGKey.prodType] as? String ?? ""
        let kernelHW = machineName()
        if !impProd.isEmpty && !kernelHW.isEmpty && impProd != kernelHW {
            throw NSError(domain: "Gestalt.MGImport", code: 2, userInfo: [NSLocalizedDescriptionKey: L("拒绝导入：该备份机型 (\(impProd)) 与本机真实硬件 (\(kernelHW)) 不一致！")])
        }

        let vaultDir = MGURL.fsGestaltURL.deletingLastPathComponent()
        if !FileManager.default.isReadableFile(atPath: vaultDir.path) {
            _ = wq.grantAccess(path: vaultDir.path)
        }
        if let liveDict = NSDictionary(contentsOf: MGURL.fsGestaltURL) {
            let impBuild = importedDict["CacheVersion"] as? String ?? ""
            let liveBuild = liveDict["CacheVersion"] as? String ?? ""
            if !impBuild.isEmpty && !liveBuild.isEmpty && impBuild != liveBuild {
                throw NSError(domain: "Gestalt.MGImport", code: 3, userInfo: [NSLocalizedDescriptionKey: L("拒绝导入：该备份系统版本 (\(impBuild)) 与当前系统 (\(liveBuild)) 不一致！")])
            }
            let impUUID = importedDict["CacheUUID"] as? String ?? ""
            let liveUUID = liveDict["CacheUUID"] as? String ?? ""
            if !impUUID.isEmpty && !liveUUID.isEmpty && impUUID.caseInsensitiveCompare(liveUUID) != .orderedSame {
                throw NSError(domain: "Gestalt.MGImport", code: 4, userInfo: [NSLocalizedDescriptionKey: L("拒绝导入：该备份的 CacheUUID 与当前系统不匹配！")])
            }
            let impLen = (importedDict["CacheData"] as? Data)?.count ?? 0
            let liveLen = (liveDict["CacheData"] as? Data)?.count ?? 0
            if impLen > 0 && liveLen > 0 && impLen != liveLen {
                throw NSError(domain: "Gestalt.MGImport", code: 5, userInfo: [NSLocalizedDescriptionKey: L("拒绝导入：该备份的 CacheData 字节长度 (\(impLen)) 与当前系统 (\(liveLen)) 不一致！")])
            }
        }

        if FileManager.default.fileExists(atPath: MGURL.savedGestaltURL.path) {
            let archiveURL = URL.documentsDirectory.appendingPathComponent("ArchivedOriginalGestalt_\(Int(Date().timeIntervalSince1970)).plist")
            try? FileManager.default.copyItem(at: MGURL.savedGestaltURL, to: archiveURL)
            mgExcludeFromCloudBackup(archiveURL)
        }

        try mgSaveOriginalBackupWithDigest(data)
        MGCacheDataCoordinator.shared.clearRecordedBaselines()
        let buildStr = (importedDict["CacheVersion"] as? String) ?? L("当前版本")
        let shaPrefix = String(mgComputeSHA256Hex(data).prefix(12))
        return .success(L("已成功校验并导入备份（版本：\(buildStr)，机型：\(impProd)，SHA-256：\(shaPrefix)...），同时已同步锁定至系统安全金库。"))
    } catch {
        return .failure(error)
    }
}

func mgResetLocalTweakPreferences() {
    let ud = UserDefaults.standard
    if let raw = ud.string(forKey: "mgCustKeyArray"),
       var arr = [MGCustomKey](rawValue: raw) {
        for idx in arr.indices {
            arr[idx].isOn = false
        }
        ud.set(arr.rawValue, forKey: "mgCustKeyArray")
    }
    ud.set("", forKey: "mgDeviceName")
    ud.set(false, forKey: "mgOverrideGates")
    ud.removeObject(forKey: MGRegionUnlockMode.defaultsKey)
    MGCacheDataCoordinator.shared.clearRecordedBaselines()
}

func mgExecuteCleanCacheRebuild(alsoResetConfigAndKeypad: Bool = false) -> Result<Void, Error> {
    let fm = FileManager.default
    let cacheDir = MGURL.fsGestaltURL.deletingLastPathComponent()
    if !fm.isWritableFile(atPath: cacheDir.path) {
        _ = wq.grantAccess(path: cacheDir.path)
    }
    do {
        if fm.fileExists(atPath: MGURL.savedGestaltURL.path) {
            let archiveURL = URL.documentsDirectory.appendingPathComponent("ArchivedOriginalGestalt_\(Int(Date().timeIntervalSince1970)).plist")
            try? fm.copyItem(at: MGURL.savedGestaltURL, to: archiveURL)
            mgExcludeFromCloudBackup(archiveURL)
            try? fm.removeItem(at: MGURL.savedGestaltURL)
        }
        try? fm.removeItem(at: MGURL.savedGestaltSHA256URL)
        try? fm.removeItem(at: MGURL.systemVaultGestaltURL)
        try? fm.removeItem(at: MGURL.systemVaultSHA256URL)

        mgResetLocalTweakPreferences()
        if alsoResetConfigAndKeypad {
            try? mgResetSystemConfigSafely()
            _ = mgResetKeypadCaches()
        }

        if fm.fileExists(atPath: MGURL.fsGestaltURL.path) {
            try fm.removeItem(at: MGURL.fsGestaltURL)
        }
        GestaltStore.shared.mgCurrentDict = NSMutableDictionary()
        return .success(())
    } catch {
        return .failure(error)
    }
}

func mgExecuteFactoryRestore(alsoResetConfigAndKeypad: Bool) -> MGFactoryRestoreOutcome {
    let fm = FileManager.default
    let cacheDir = MGURL.fsGestaltURL.deletingLastPathComponent()
    if !fm.isWritableFile(atPath: cacheDir.path) {
        let res = wq.grantAccess(path: cacheDir.path)
        if !res.0 && !fm.isWritableFile(atPath: cacheDir.path) {
            return .failed(reason: L("获取 MobileGestalt 目录写入权限失败，请完全退出并重新打开本应用后再试。"))
        }
    }

    // If local Documents backup is missing, try recovering from SystemGroup vault first
    if !fm.fileExists(atPath: MGURL.savedGestaltURL.path),
       mgHasSyncedSystemVault(),
       let vaultData = try? Data(contentsOf: MGURL.systemVaultGestaltURL) {
        let hex = mgComputeSHA256Hex(vaultData)
        try? vaultData.write(to: MGURL.savedGestaltURL, options: .atomic)
        mgExcludeFromCloudBackup(MGURL.savedGestaltURL)
        try? Data(hex.utf8).write(to: MGURL.savedGestaltSHA256URL, options: .atomic)
        mgExcludeFromCloudBackup(MGURL.savedGestaltSHA256URL)
    }

    let integrityCheck = mgVerifyOriginalBackupIntegrity()
    guard integrityCheck.0 else {
        return .blockedNeedsCleanRebuild(
            title: L("原始备份缺失或校验未通过！"),
            reason: L("\(integrityCheck.1)\n\n你可以选择下方的「重建系统纯净缓存」，让 iOS 在重启时直接从主板硬件熔丝重新生成 100% 参数。")
        )
    }

    guard let mgDictToApply = NSMutableDictionary(contentsOf: MGURL.savedGestaltURL) else {
        return .blockedNeedsCleanRebuild(
            title: L("无法读取原始备份！"),
            reason: L("未找到有效的 OriginalGestalt.plist。可使用下方「重建系统纯净缓存」在重启时自动重建配置。")
        )
    }

    if let liveDict = NSDictionary(contentsOf: MGURL.fsGestaltURL) {
        let ogBuild = mgDictToApply["CacheVersion"] as? String ?? ""
        let liveBuild = liveDict["CacheVersion"] as? String ?? ""
        if !ogBuild.isEmpty && !liveBuild.isEmpty && ogBuild != liveBuild {
            return .blockedNeedsCleanRebuild(
                title: L("已安全拦截跨 iOS 版本备份覆盖"),
                reason: L("检测到原始备份来自旧版系统 (\(ogBuild))，而当前系统已升级至 \(liveBuild)，二进制槽位布局已变化，直接覆盖存在风险。\n\n点击下方「重建系统纯净缓存」即可安全删除旧缓存，并在重启后由 \(liveBuild) 系统自动重算 100% 参数！")
            )
        }

        let ogUUID = mgDictToApply["CacheUUID"] as? String ?? ""
        let liveUUID = liveDict["CacheUUID"] as? String ?? ""
        if !ogUUID.isEmpty && !liveUUID.isEmpty && ogUUID.caseInsensitiveCompare(liveUUID) != .orderedSame {
            return .blockedNeedsCleanRebuild(
                title: L("已安全拦截不匹配的 CacheUUID 还原"),
                reason: L("原始备份的 CacheUUID (\(ogUUID)) 与当前系统 (\(liveUUID)) 不一致，安全护栏已阻止直接覆盖。\n\n点击「重建系统纯净缓存」并重启即可安全恢复 100% 状态。")
            )
        }

        let ogCacheLen = (mgDictToApply["CacheData"] as? Data)?.count ?? 0
        let liveCacheLen = (liveDict["CacheData"] as? Data)?.count ?? 0
        if ogCacheLen > 0 && liveCacheLen > 0 && ogCacheLen != liveCacheLen {
            return .blockedNeedsCleanRebuild(
                title: L("已安全拦截长度不一致的二进制缓存还原"),
                reason: L("原始备份的 CacheData 长度 (\(ogCacheLen) 字节) 与当前系统 (\(liveCacheLen) 字节) 不一致，已阻止直接写入！\n\n点击「重建系统纯净缓存」并重启即可安全恢复 100% 状态。")
            )
        }

        let ogExtra = mgDictToApply["CacheExtra"] as? NSDictionary
        let ogProd = ogExtra?[MGKey.prodType] as? String ?? ""
        let actualHW = machineName()
        if !ogProd.isEmpty && !actualHW.isEmpty && ogProd != actualHW {
            return .blockedNeedsCleanRebuild(
                title: L("已拦截跨机型备份还原！"),
                reason: L("该备份来自其他机型 (\(ogProd))，与本机真实硬件 (\(actualHW)) 不符，直接写入会导致白苹果软砖！请点击「重建系统纯净缓存」恢复本机配置。")
            )
        }
    }

    do {
        let data = try PropertyListSerialization.data(fromPropertyList: mgDictToApply, format: .binary, options: 0)
        let res = mgWriteDetailed(data, allowVerifiedFactoryRestore: true)
        guard res.0 else {
            return .failed(reason: res.1)
        }

        mgResetLocalTweakPreferences()
        var extraResetNotes: [String] = []
        if alsoResetConfigAndKeypad {
            if (try? mgResetSystemConfigSafely()) != nil {
                extraResetNotes.append(L("已清除锁屏文字/资产铭牌与伪监管残留"))
            }
            if mgResetKeypadCaches() {
                extraResetNotes.append(L("已重置自定义拨号键盘缓存"))
            }
        }

        if let freshBytes = try? Data(contentsOf: MGURL.fsGestaltURL),
           let freshDict = try? PropertyListSerialization.propertyList(from: freshBytes, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary {
            GestaltStore.shared.mgCurrentDict = freshDict
        }

        var summary = MGMsg.revertComp
        if !extraResetNotes.isEmpty {
            let joinedNotes = extraResetNotes.joined(separator: L("；"))
            summary += L("\n\n附加恢复项：\(joinedNotes)。")
        }
        return .restoredSuccessfully(details: summary)
    } catch {
        return .failed(reason: error.localizedDescription)
    }
}

func mgIsDangerousCacheExtraKey(_ key: String) -> String? {
    let blocked: [String: String] = [
        "zHeENZu+wbg7PUprwNwBWg": L("RegionInfo（iOS 27 非缓存键，注入将触发开机缓存重置）"),
        "0L5PkT61qoH1b/B1USWqjQ": L("RegionalBehaviorChinaBrick（非缓存硬件键，注入将触发开机重置）"),
        "gD8SNRcHQeIxCAvsp+2vjA": L("WSKU（无线电射频校准数据，篡改可致 Wi-Fi/蓝牙瘫痪）"),
        "sFTm4FEVKVfdZ0ChdwQY1g": L("WifiAntennaSKUVersion（天线校准参数，禁止篡改）"),
        "91LyMcx4z1w3SGVeqteMnA": L("BasebandRegionSKU（基带射频参数，篡改可致基带死锁）"),
        "iyfxmLogGVIaH7aEgqwcIA": L("green-tea（属于 CacheData 二进制槽位，禁止注入 CacheExtra）"),
        "4snMZS8LJkSctKypt2m+xA": L("not-green-tea（属于 CacheData 二进制槽位，禁止注入 CacheExtra）"),
        "hiHut/WR+B9Lx/vd0WyeNg": L("wapi（属于 CacheData 二进制槽位，禁止注入 CacheExtra）"),
        "green-tea": L("green-tea（明文冲突键，禁止注入 CacheExtra）"),
        "not-green-tea": L("not-green-tea（明文冲突键，禁止注入 CacheExtra）"),
        "wapi": L("wapi（明文冲突键，禁止注入 CacheExtra）"),
        "aVL5GE3tx0LSCI/ErfrJGA": L("混音 Audio Mix（属于 CacheData 二进制槽位，请直接使用主界面对应开关）"),
        "X6NGcYcvHmbqlR8hLXASJA": L("空间音频录制（属于 CacheData 二进制槽位，请直接使用主界面对应开关）"),
        "/EVOCjM/Nmb2roP5ebtEFA": L("FaceTime 空间音频（属于 CacheData 二进制槽位，请直接使用主界面对应开关）"),
        "gQDt76Te0SPw7N8oTLrBFw": L("按下快门瞬间抓拍（属于 CacheData 二进制槽位，请直接使用主界面对应开关）"),
        "4fh9efw4o1yaFqkXNCXoeA": L("高血压趋势评估（属于 CacheData 二进制槽位，请直接使用主界面对应开关）"),
        "CacheData": L("顶层系统保留字段"),
        "CacheUUID": L("顶层系统保留字段"),
        "CacheVersion": L("顶层系统保留字段")
    ]
    return blocked[key]
}

func mgWriteDetailed(_ data: Data, allowVerifiedFactoryRestore: Bool = false) -> (Bool, String) {
    let preCheck = mgValidatePlistData(data)
    guard preCheck.0 else {
        print("(mg) pre-write validation failed: \(preCheck.1)")
        return preCheck
    }

    guard let originalBytes = try? Data(contentsOf: MGURL.fsGestaltURL), !originalBytes.isEmpty else {
        let msg = L("读取设备当前 MobileGestalt 原始文件失败（文件为空或无权限），已中止写入以保护系统！")
        print("(mg) \(msg)")
        return (false, msg)
    }

    // Strict pre-write CacheData verification:
    // - Normal edits enforce allowedOffsets transition check against liveDiskDict;
    // - SHA-256 verified factory backup restoration validates targetDict directly against loaded libMobileGestalt.dylib
    //   so even previously corrupted eSIM / cellular / ISP bytes in liveDiskDict can be healed back to factory state!
    if let liveDiskDict = try? PropertyListSerialization.propertyList(from: originalBytes, options: [], format: nil) as? NSDictionary,
       let targetDict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? NSDictionary {
        if allowVerifiedFactoryRestore {
            if case .failure(let targetErr) = MGCacheDataCoordinator.shared.resolveValidated(for: targetDict) {
                print("[!] (mg) Factory restore target CacheData validation failed: \(targetErr.localizedDescription)")
                return (false, targetErr.localizedDescription)
            }
        } else {
            if case .failure(let cacheErr) = MGCacheDataCoordinator.shared.validateTransition(from: liveDiskDict, to: targetDict) {
                print("[!] (mg) CacheData pre-write check rejected write: \(cacheErr.localizedDescription)")
                return (false, cacheErr.localizedDescription)
            }
        }
    }


    // Unconditionally enforce safe in-place write (pwrite + tail truncate + F_FULLFSYNC) to preserve Inode & POSIX attributes
    let res = writeFileAtomically(data, to: MGURL.fsGestaltURL)
    if !res.0 {
        print("(mg) write failed: \(res.1)")
        return (false, L("写入系统文件失败：\(res.1)"))
    }

    // Full readback & plist structural/type verification
    do {
        let readbackBytes = try Data(contentsOf: MGURL.fsGestaltURL)
        let readbackCheck = mgValidatePlistData(readbackBytes)
        guard readbackBytes == data,
              readbackCheck.0,
              let expectedDict = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? NSDictionary,
              let actualDict = try PropertyListSerialization.propertyList(from: readbackBytes, options: [], format: nil) as? NSDictionary,
              mgPlistValuesEqual(expectedDict, actualDict) else {
            throw NSError(domain: "Gestalt.MGVerify", code: -1, userInfo: [NSLocalizedDescriptionKey: L("磁盘读回数据与预期键值/类型不一致")])
        }
        print("(mg) readback verified (\(readbackBytes.count) bytes)")
        return (true, "succeeded")
    } catch {
        print("(mg) readback verification failed (\(error.localizedDescription))! Rolling back previous bytes...")
        let rollbackOK = writeFileAtomically(originalBytes, to: MGURL.fsGestaltURL).0
        let verifiedRollback = ((try? Data(contentsOf: MGURL.fsGestaltURL)) == originalBytes)
        if rollbackOK && verifiedRollback {
            return (false, L("写后读回校验未通过（\(error.localizedDescription)），已自动原位安全回滚至修改前状态！"))
        } else {
            return (false, L("写后读回校验失败且自动回滚异常，请勿重启并前往高级设置检查缓存！"))
        }
    }
}

func mgWrite(_ data: Data) -> Bool {
    return mgWriteDetailed(data).0
}

func currentOriginalMachineName() -> String {
    if let saved = UserDefaults.standard.string(forKey: "ogMachineName"), !saved.isEmpty {
        return saved
    }
    return machineName()
}

/// Returns the true factory hardware ProductType (immune to in-memory or active ProductType spoofing)
func originalHardwareProductType() -> String {
    if let ogDict = NSDictionary(contentsOf: MGURL.savedGestaltURL),
       let ogExtra = ogDict["CacheExtra"] as? NSDictionary,
       let ogProd = ogExtra[MGKey.prodType] as? String,
       !ogProd.isEmpty {
        return ogProd
    }
    return currentOriginalMachineName()
}

// MARK: - Safe Read-Only Live MGCopyAnswer Probe (+1 Copy Rule Compliant)

private typealias MGCopyAnswerFn = @convention(c) (CFString) -> Unmanaged<CFTypeRef>?

private let resolvedMGCopyAnswer: MGCopyAnswerFn? = {
    let handle = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY | RTLD_LOCAL)
    guard let sym = dlsym(handle ?? UnsafeMutableRawPointer(bitPattern: -2), "MGCopyAnswer") else {
        return nil
    }
    return unsafeBitCast(sym, to: MGCopyAnswerFn.self)
}()

func mgQueryLiveRaw(forKey key: String) -> CFTypeRef? {
    #if os(iOS) && !targetEnvironment(simulator)
    guard let fn = resolvedMGCopyAnswer, !key.isEmpty else { return nil }
    // MGCopyAnswer follows CoreFoundation's +1 Copy rule; takeRetainedValue() transfers ownership to ARC without leaking
    return fn(key as CFString)?.takeRetainedValue()
    #else
    return nil
    #endif
}

func mgQueryLiveBool(forKey key: String) -> Bool? {
    guard let val = mgQueryLiveRaw(forKey: key) else { return nil }
    let typeID = CFGetTypeID(val)
    if typeID == CFBooleanGetTypeID() {
        return CFBooleanGetValue((val as! CFBoolean))
    }
    if let num = val as? NSNumber {
        return num.boolValue
    }
    return nil
}

func mgQueryLiveString(forKey key: String) -> String? {
    guard let val = mgQueryLiveRaw(forKey: key) else { return nil }
    return val as? String
}

func mgQueryLiveFormatted(forKey key: String) -> String {
    guard let val = mgQueryLiveRaw(forKey: key) else {
        return L("nil (未返回 / 默认关闭)")
    }
    let typeID = CFGetTypeID(val)
    if typeID == CFBooleanGetTypeID() {
        return CFBooleanGetValue((val as! CFBoolean)) ? "true" : "false"
    }
    if let num = val as? NSNumber {
        if CFNumberIsFloatType(num) {
            return "\(num.doubleValue) (Float)"
        }
        return "\(num.stringValue) (Int)"
    }
    if let str = val as? String {
        return str.isEmpty ? "\"\"" : str
    }
    if let data = val as? Data {
        return L("<Data: \(data.count) 字节>")
    }
    if let arr = val as? NSArray {
        return L("<Array: \(arr.count) 项>")
    }
    if let dict = val as? NSDictionary {
        return L("<Dict: \(dict.count) 项>")
    }
    return String(describing: val)
}

/// Maps Mainland China / International models & ProductTypes to US (LL/A) RegulatoryModelNumber (97JDvERpVwO+GHtthIh7hA)
func usRegulatoryModelNumber(productType: String, originalRegModel: String = "") -> String? {
    let regModelMap: [String: String] = [
        // iPhone 18 / Duo Series (China / HK / Intl -> US)
        "A3718": "A3473", "A3717": "A3473", "A3716": "A3473", // iPhone 18 Pro Max -> US A3473
        "A3715": "A3472", "A3714": "A3472", "A3713": "A3472", // iPhone 18 Pro -> US A3472
        "A3721": "A3447", "A3720": "A3447", "A3719": "A3447", // iPhone Duo -> US A3447
        // iPhone 17 / Air / 17e Series
        "A3521": "A3258", "A3520": "A3258", "A3519": "A3258",                   // iPhone 17 -> US A3258
        "A3524": "A3256", "A3523": "A3256", "A3522": "A3256",                   // iPhone 17 Pro -> US A3256
        "A3527": "A3257", "A3526": "A3257", "A3525": "A3257",                   // iPhone 17 Pro Max -> US A3257
        "A3518": "A3260", "A3517": "A3260", "A3516": "A3260",                   // iPhone Air -> US A3260
        "A3635": "A3575", "A3634": "A3575",                   // iPhone 17e -> US A3575
        // iPhone 16 / 16e Series
        "A3288": "A3081", "A3287": "A3081", "A3286": "A3081",                   // iPhone 16 -> US A3081
        "A3291": "A3082", "A3290": "A3082", "A3289": "A3082",                   // iPhone 16 Plus -> US A3082
        "A3294": "A3083", "A3293": "A3083", "A3292": "A3083",                   // iPhone 16 Pro -> US A3083
        "A3297": "A3084", "A3296": "A3084", "A3295": "A3084",                   // iPhone 16 Pro Max -> US A3084
        "A3410": "A3212", "A3409": "A3212", "A3408": "A3212",                   // iPhone 16e -> US A3212
        // iPhone 15 Series
        "A3092": "A2846", "A3090": "A2846", "A3089": "A2846",                   // iPhone 15 -> US A2846
        "A3096": "A2847", "A3094": "A2847", "A3093": "A2847",                   // iPhone 15 Plus -> US A2847
        "A3104": "A2848", "A3102": "A2848", "A3101": "A2848",                   // iPhone 15 Pro -> US A2848
        "A3108": "A2849", "A3106": "A2849", "A3105": "A2849",                   // iPhone 15 Pro Max -> US A2849
        // iPhone 14 Series
        "A2884": "A2649", "A2881": "A2649", "A2883": "A2649", "A2882": "A2649", // iPhone 14 -> US A2649
        "A2888": "A2632", "A2885": "A2632", "A2887": "A2632", "A2886": "A2632", // iPhone 14 Plus -> US A2632
        "A2892": "A2650", "A2889": "A2650", "A2891": "A2650", "A2890": "A2650", // iPhone 14 Pro -> US A2650
        "A2896": "A2651", "A2893": "A2651", "A2895": "A2651", "A2894": "A2651", // iPhone 14 Pro Max -> US A2651
        // iPhone 13 Series
        "A2634": "A2482", "A2631": "A2482", "A2635": "A2482", "A2633": "A2482", // iPhone 13 -> US A2482
        "A2629": "A2481", "A2626": "A2481", "A2630": "A2481", "A2628": "A2481", // iPhone 13 mini -> US A2481
        "A2639": "A2483", "A2636": "A2483", "A2640": "A2483", "A2638": "A2483", // iPhone 13 Pro -> US A2483
        "A2644": "A2484", "A2641": "A2484", "A2645": "A2484", "A2643": "A2484", // iPhone 13 Pro Max -> US A2484
        // iPhone 12 Series
        "A2404": "A2172", "A2402": "A2172", "A2403": "A2172",                   // iPhone 12 -> US A2172
        "A2400": "A2176", "A2398": "A2176", "A2399": "A2176",                   // iPhone 12 mini -> US A2176
        "A2408": "A2341", "A2406": "A2341", "A2407": "A2341",                   // iPhone 12 Pro -> US A2341
        "A2412": "A2342", "A2410": "A2342", "A2411": "A2342",                   // iPhone 12 Pro Max -> US A2342
        // iPhone SE
        "A2298": "A2275", "A2296": "A2275",                                     // iPhone SE (2nd generation) -> US A2275
        "A2785": "A2595", "A2782": "A2595", "A2784": "A2595", "A2783": "A2595", // iPhone SE (3rd generation) -> US A2595
        // iPad (A-number -> US number; mmWave is the US cellular number where it exists)
        "A2460": "A2301", "A2459": "A2301",                   // iPad Pro 11-inch (3rd generation) -> US A2301
        "A2462": "A2379", "A2461": "A2379",                   // iPad Pro 12.9-inch (5th generation) -> US A2379
        "A2591": "A2589",                                     // iPad Air (5th generation) -> US A2589
        "A2762": "A2435", "A2761": "A2435",                   // iPad Pro 11-inch (4th generation) -> US A2435
        "A2766": "A2764", "A2437": "A2764",                   // iPad Pro 12.9-inch (6th generation) -> US A2764
        "A2900": "A2899",                                     // iPad Air 13-inch (M2) -> US A2899
        "A2904": "A2903",                                     // iPad Air 11-inch (M2) -> US A2903
        "A3270": "A3267",                                     // iPad Air 11-inch (M3) -> US A3267
        "A3271": "A3269",                                     // iPad Air 13-inch (M3) -> US A3269
        "A2996": "A2995",                                     // iPad mini (A17 Pro) -> US A2995
        "A3006": "A2837",                                     // iPad Pro 11-inch (M4) -> US A2837
        "A3007": "A2926",                                     // iPad Pro 13-inch (M4) -> US A2926
        // iPad 2025-2026 models (no mmWave variant; US number is the standard cellular number)
        "A3356": "A3355",                                     // iPad (A16) -> US A3355
        "A3463": "A3460",                                     // iPad Air 11-inch (M4) -> US A3460
        "A3464": "A3462",                                     // iPad Air 13-inch (M4) -> US A3462
        "A3359": "A3358",                                     // iPad Pro 11-inch (M5) -> US A3358
        "A3362": "A3361",                                     // iPad Pro 13-inch (M5) -> US A3361
        "A3597": "A3596"                                      // iPad mini (A20 Pro) -> US A3596
    ]
    
    if let mapped = regModelMap[originalRegModel] {
        return mapped
    }
    
    let productTypeMap: [String: String] = [
        // iPhone 12 / SE Series
        "iPhone12,8": "A2275",
        "iPhone13,1": "A2176",
        "iPhone13,2": "A2172",
        "iPhone13,3": "A2341",
        "iPhone13,4": "A2342",
        // iPhone 13 / SE Series
        "iPhone14,2": "A2483",
        "iPhone14,3": "A2484",
        "iPhone14,4": "A2481",
        "iPhone14,5": "A2482",
        "iPhone14,6": "A2595",
        // iPhone 14 Series
        "iPhone14,7": "A2649",
        "iPhone14,8": "A2632",
        "iPhone15,2": "A2650",
        "iPhone15,3": "A2651",
        // iPhone 15 Series
        "iPhone15,4": "A2846",
        "iPhone15,5": "A2847",
        "iPhone16,1": "A2848",
        "iPhone16,2": "A2849",
        // iPhone 16 Series
        "iPhone17,1": "A3083",
        "iPhone17,2": "A3084",
        "iPhone17,3": "A3081",
        "iPhone17,4": "A3082",
        "iPhone17,5": "A3212",
        // iPhone 17 / Air / 17e Series
        "iPhone18,1": "A3256",
        "iPhone18,2": "A3257",
        "iPhone18,3": "A3258",
        "iPhone18,4": "A3260",
        "iPhone18,5": "A3575",
        // iPhone 18 / Duo Series (including regional/China board ProductTypes)
        "iPhone19,1": "A3471",
        "iPhone19,2": "A3472",
        "iPhone19,3": "A3473",
        "iPhone19,4": "A3447",
        "iPhone19,5": "A3471",
        "iPhone19,6": "A3472",
        "iPhone19,7": "A3473",
        "iPhone19,8": "A3447",
        // Apple Intelligence iPads
        "iPad13,4": "A2377", "iPad13,5": "A2301", "iPad13,6": "A2301", "iPad13,7": "A2301",
        "iPad13,8": "A2378", "iPad13,9": "A2379", "iPad13,10": "A2379", "iPad13,11": "A2379",
        "iPad13,16": "A2588", "iPad13,17": "A2589",
        "iPad14,3": "A2759", "iPad14,4": "A2435",
        "iPad14,5": "A2436", "iPad14,6": "A2764",
        "iPad14,8": "A2902", "iPad14,9": "A2903",
        "iPad14,10": "A2898", "iPad14,11": "A2899",
        "iPad15,3": "A3266", "iPad15,4": "A3267",
        "iPad15,5": "A3268", "iPad15,6": "A3269",
        "iPad16,1": "A2993", "iPad16,2": "A2995",
        "iPad16,3": "A2836", "iPad16,4": "A2837",
        "iPad16,5": "A2925", "iPad16,6": "A2926",
        // 2025-2026 models (iPad A16, iPad Air M4, iPad Pro M5, iPad mini A20 Pro)
        "iPad15,7": "A3354", "iPad15,8": "A3355",
        "iPad16,8": "A3459", "iPad16,9": "A3460",
        "iPad16,10": "A3461", "iPad16,11": "A3462",
        "iPad17,1": "A3357", "iPad17,2": "A3358",
        "iPad17,3": "A3360", "iPad17,4": "A3361",
        "iPad19,1": "A3595", "iPad19,2": "A3596"
    ]
    
    return productTypeMap[productType]
}

// MARK: - Multi-region support

/// Target region for 更改地区 (region unlock). Default is US (.us), preserving the original behaviour.
enum MGTargetRegion: String, CaseIterable, Identifiable {
    case us = "us"
    case jp = "jp"
    case tw = "tw"
    case hk = "hk"
    case sg = "sg"
    case uk = "uk"
    case de = "de"

    static let defaultsKey = "mgTargetRegion"
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .us: return L("美国")
        case .jp: return L("日本")
        case .tw: return L("台湾")
        case .hk: return L("香港")
        case .sg: return L("新加坡")
        case .uk: return L("英国")
        case .de: return L("德国")
        }
    }

    /// MobileGestalt RegionCode for this region. Region codes changed with iPhone 17:
    /// Taiwan / Hong Kong / Singapore / UK use different codes on iPhone 17+ (iPhone18,x / iPhone19,x)
    /// than on earlier generations. Apple publishes no official RegionCode list; these come from
    /// retail part numbers (suffix = code + "/A") and community lists (The Apple Wiki Model Regions).
    func regionCode(forProductType productType: String) -> String {
        let is17Plus = productType.hasPrefix("iPhone18,") || productType.hasPrefix("iPhone19,")
        switch self {
        case .us: return "LL"
        case .jp: return "J"
        case .tw: return is17Plus ? "ZP" : "TA"
        case .hk: return is17Plus ? "ZA" : "ZP"
        case .sg: return is17Plus ? "X" : "ZA"
        case .uk: return is17Plus ? "QN" : "B"
        case .de: return "ZD"
        }
    }

    func regionSuffix(forProductType productType: String) -> String {
        regionCode(forProductType: productType) + "/A"
    }
}

/// One iPhone / iPad model with its RegulatoryModelNumber (Axxxx) per region.
/// Source: Apple Support "Identify your iPhone model" (support.apple.com/en-us/108044).
/// Taiwan / Singapore / UK / Germany usually share one number ("other countries and regions").
private struct MGRegionModelGroup {
    let productTypes: [String]
    /// MGTargetRegion.rawValue -> A-number
    let numbers: [String: String]
}

private let mgRegionModelGroups: [MGRegionModelGroup] = [
    // iPhone 12 Series
    MGRegionModelGroup(productTypes: ["iPhone13,1"], numbers: ["us": "A2176", "jp": "A2398", "tw": "A2399", "hk": "A2400", "sg": "A2399", "uk": "A2399", "de": "A2399"]),
    MGRegionModelGroup(productTypes: ["iPhone13,2"], numbers: ["us": "A2172", "jp": "A2402", "tw": "A2403", "hk": "A2404", "sg": "A2403", "uk": "A2403", "de": "A2403"]),
    MGRegionModelGroup(productTypes: ["iPhone13,3"], numbers: ["us": "A2341", "jp": "A2406", "tw": "A2407", "hk": "A2408", "sg": "A2407", "uk": "A2407", "de": "A2407"]),
    MGRegionModelGroup(productTypes: ["iPhone13,4"], numbers: ["us": "A2342", "jp": "A2410", "tw": "A2411", "hk": "A2412", "sg": "A2411", "uk": "A2411", "de": "A2411"]),
    // iPhone SE (2nd generation): only three variants — Japan / Taiwan / Hong Kong / Singapore / UK / Germany all use the "other" number
    MGRegionModelGroup(productTypes: ["iPhone12,8"], numbers: ["us": "A2275", "jp": "A2296", "tw": "A2296", "hk": "A2296", "sg": "A2296", "uk": "A2296", "de": "A2296"]),
    // iPhone 13 Series
    MGRegionModelGroup(productTypes: ["iPhone14,4"], numbers: ["us": "A2481", "jp": "A2626", "tw": "A2628", "hk": "A2629", "sg": "A2628", "uk": "A2628", "de": "A2628"]),
    MGRegionModelGroup(productTypes: ["iPhone14,5"], numbers: ["us": "A2482", "jp": "A2631", "tw": "A2633", "hk": "A2634", "sg": "A2633", "uk": "A2633", "de": "A2633"]),
    MGRegionModelGroup(productTypes: ["iPhone14,2"], numbers: ["us": "A2483", "jp": "A2636", "tw": "A2638", "hk": "A2639", "sg": "A2638", "uk": "A2638", "de": "A2638"]),
    MGRegionModelGroup(productTypes: ["iPhone14,3"], numbers: ["us": "A2484", "jp": "A2641", "tw": "A2643", "hk": "A2644", "sg": "A2643", "uk": "A2643", "de": "A2643"]),
    // iPhone SE (3rd generation): Japan has its own number; Hong Kong uses the "other" number (Apple lists China only for A2785)
    MGRegionModelGroup(productTypes: ["iPhone14,6"], numbers: ["us": "A2595", "jp": "A2782", "tw": "A2783", "hk": "A2783", "sg": "A2783", "uk": "A2783", "de": "A2783"]),
    // iPhone 14 Series
    MGRegionModelGroup(productTypes: ["iPhone14,7"], numbers: ["us": "A2649", "jp": "A2881", "tw": "A2882", "hk": "A2884", "sg": "A2882", "uk": "A2882", "de": "A2882"]),
    MGRegionModelGroup(productTypes: ["iPhone14,8"], numbers: ["us": "A2632", "jp": "A2885", "tw": "A2886", "hk": "A2888", "sg": "A2886", "uk": "A2886", "de": "A2886"]),
    MGRegionModelGroup(productTypes: ["iPhone15,2"], numbers: ["us": "A2650", "jp": "A2889", "tw": "A2890", "hk": "A2892", "sg": "A2890", "uk": "A2890", "de": "A2890"]),
    MGRegionModelGroup(productTypes: ["iPhone15,3"], numbers: ["us": "A2651", "jp": "A2893", "tw": "A2894", "hk": "A2896", "sg": "A2894", "uk": "A2894", "de": "A2894"]),
    // iPhone 15 Series
    MGRegionModelGroup(productTypes: ["iPhone15,4"], numbers: ["us": "A2846", "jp": "A3089", "tw": "A3090", "hk": "A3092", "sg": "A3090", "uk": "A3090", "de": "A3090"]),
    MGRegionModelGroup(productTypes: ["iPhone15,5"], numbers: ["us": "A2847", "jp": "A3093", "tw": "A3094", "hk": "A3096", "sg": "A3094", "uk": "A3094", "de": "A3094"]),
    MGRegionModelGroup(productTypes: ["iPhone16,1"], numbers: ["us": "A2848", "jp": "A3101", "tw": "A3102", "hk": "A3104", "sg": "A3102", "uk": "A3102", "de": "A3102"]),
    MGRegionModelGroup(productTypes: ["iPhone16,2"], numbers: ["us": "A2849", "jp": "A3105", "tw": "A3106", "hk": "A3108", "sg": "A3106", "uk": "A3106", "de": "A3106"]),
    // iPhone 16 / 16e Series
    MGRegionModelGroup(productTypes: ["iPhone17,3"], numbers: ["us": "A3081", "jp": "A3286", "tw": "A3287", "hk": "A3288", "sg": "A3287", "uk": "A3287", "de": "A3287"]),
    MGRegionModelGroup(productTypes: ["iPhone17,4"], numbers: ["us": "A3082", "jp": "A3289", "tw": "A3290", "hk": "A3291", "sg": "A3290", "uk": "A3290", "de": "A3290"]),
    MGRegionModelGroup(productTypes: ["iPhone17,1"], numbers: ["us": "A3083", "jp": "A3292", "tw": "A3293", "hk": "A3294", "sg": "A3293", "uk": "A3293", "de": "A3293"]),
    MGRegionModelGroup(productTypes: ["iPhone17,2"], numbers: ["us": "A3084", "jp": "A3295", "tw": "A3296", "hk": "A3297", "sg": "A3296", "uk": "A3296", "de": "A3296"]),
    // iPhone 16e: Japan A3409 per Apple's page (one secondary source lists A3408 instead — unverified)
    MGRegionModelGroup(productTypes: ["iPhone17,5"], numbers: ["us": "A3212", "jp": "A3409", "tw": "A3409", "hk": "A3409", "sg": "A3409", "uk": "A3409", "de": "A3409"]),
    // iPhone 17 / Air / 17e Series
    MGRegionModelGroup(productTypes: ["iPhone18,3"], numbers: ["us": "A3258", "jp": "A3519", "tw": "A3520", "hk": "A3520", "sg": "A3520", "uk": "A3520", "de": "A3520"]),
    MGRegionModelGroup(productTypes: ["iPhone18,1"], numbers: ["us": "A3256", "jp": "A3522", "tw": "A3523", "hk": "A3523", "sg": "A3523", "uk": "A3523", "de": "A3523"]),
    MGRegionModelGroup(productTypes: ["iPhone18,2"], numbers: ["us": "A3257", "jp": "A3525", "tw": "A3526", "hk": "A3526", "sg": "A3526", "uk": "A3526", "de": "A3526"]),
    MGRegionModelGroup(productTypes: ["iPhone18,4"], numbers: ["us": "A3260", "jp": "A3516", "tw": "A3517", "hk": "A3517", "sg": "A3517", "uk": "A3517", "de": "A3517"]),
    MGRegionModelGroup(productTypes: ["iPhone18,5"], numbers: ["us": "A3575", "jp": "A3575", "tw": "A3634", "hk": "A3634", "sg": "A3634", "uk": "A3634", "de": "A3634"]),
    // iPhone 18 Pro / Pro Max / Duo Series (base iPhone 18 has no non-US rows: Apple has not released it)
    MGRegionModelGroup(productTypes: ["iPhone19,2", "iPhone19,6"], numbers: ["us": "A3472", "jp": "A3713", "tw": "A3714", "hk": "A3714", "sg": "A3714", "uk": "A3714", "de": "A3714"]),
    MGRegionModelGroup(productTypes: ["iPhone19,3", "iPhone19,7"], numbers: ["us": "A3473", "jp": "A3716", "tw": "A3717", "hk": "A3717", "sg": "A3717", "uk": "A3717", "de": "A3717"]),
    MGRegionModelGroup(productTypes: ["iPhone19,4", "iPhone19,8"], numbers: ["us": "A3447", "jp": "A3719", "tw": "A3720", "hk": "A3720", "sg": "A3720", "uk": "A3720", "de": "A3720"]),
    // iPad: Wi-Fi models have a single number for all regions; cellular models use the
    // standard cellular number for jp/tw/hk/sg/uk/de (the China variant is China mainland
    // only) and the mmWave number for the US where one exists.
    MGRegionModelGroup(productTypes: ["iPad13,4"], numbers: ["us": "A2377", "jp": "A2377", "tw": "A2377", "hk": "A2377", "sg": "A2377", "uk": "A2377", "de": "A2377"]),
    MGRegionModelGroup(productTypes: ["iPad13,5", "iPad13,6", "iPad13,7"], numbers: ["us": "A2301", "jp": "A2459", "tw": "A2459", "hk": "A2459", "sg": "A2459", "uk": "A2459", "de": "A2459"]),
    MGRegionModelGroup(productTypes: ["iPad13,8"], numbers: ["us": "A2378", "jp": "A2378", "tw": "A2378", "hk": "A2378", "sg": "A2378", "uk": "A2378", "de": "A2378"]),
    MGRegionModelGroup(productTypes: ["iPad13,9", "iPad13,10", "iPad13,11"], numbers: ["us": "A2379", "jp": "A2461", "tw": "A2461", "hk": "A2461", "sg": "A2461", "uk": "A2461", "de": "A2461"]),
    MGRegionModelGroup(productTypes: ["iPad13,16"], numbers: ["us": "A2588", "jp": "A2588", "tw": "A2588", "hk": "A2588", "sg": "A2588", "uk": "A2588", "de": "A2588"]),
    MGRegionModelGroup(productTypes: ["iPad13,17"], numbers: ["us": "A2589", "jp": "A2589", "tw": "A2589", "hk": "A2589", "sg": "A2589", "uk": "A2589", "de": "A2589"]),
    MGRegionModelGroup(productTypes: ["iPad14,3"], numbers: ["us": "A2759", "jp": "A2759", "tw": "A2759", "hk": "A2759", "sg": "A2759", "uk": "A2759", "de": "A2759"]),
    MGRegionModelGroup(productTypes: ["iPad14,4"], numbers: ["us": "A2435", "jp": "A2761", "tw": "A2761", "hk": "A2761", "sg": "A2761", "uk": "A2761", "de": "A2761"]),
    MGRegionModelGroup(productTypes: ["iPad14,5"], numbers: ["us": "A2436", "jp": "A2436", "tw": "A2436", "hk": "A2436", "sg": "A2436", "uk": "A2436", "de": "A2436"]),
    MGRegionModelGroup(productTypes: ["iPad14,6"], numbers: ["us": "A2764", "jp": "A2437", "tw": "A2437", "hk": "A2437", "sg": "A2437", "uk": "A2437", "de": "A2437"]),
    MGRegionModelGroup(productTypes: ["iPad14,8"], numbers: ["us": "A2902", "jp": "A2902", "tw": "A2902", "hk": "A2902", "sg": "A2902", "uk": "A2902", "de": "A2902"]),
    MGRegionModelGroup(productTypes: ["iPad14,9"], numbers: ["us": "A2903", "jp": "A2903", "tw": "A2903", "hk": "A2903", "sg": "A2903", "uk": "A2903", "de": "A2903"]),
    MGRegionModelGroup(productTypes: ["iPad14,10"], numbers: ["us": "A2898", "jp": "A2898", "tw": "A2898", "hk": "A2898", "sg": "A2898", "uk": "A2898", "de": "A2898"]),
    MGRegionModelGroup(productTypes: ["iPad14,11"], numbers: ["us": "A2899", "jp": "A2899", "tw": "A2899", "hk": "A2899", "sg": "A2899", "uk": "A2899", "de": "A2899"]),
    MGRegionModelGroup(productTypes: ["iPad15,3"], numbers: ["us": "A3266", "jp": "A3266", "tw": "A3266", "hk": "A3266", "sg": "A3266", "uk": "A3266", "de": "A3266"]),
    MGRegionModelGroup(productTypes: ["iPad15,4"], numbers: ["us": "A3267", "jp": "A3267", "tw": "A3267", "hk": "A3267", "sg": "A3267", "uk": "A3267", "de": "A3267"]),
    MGRegionModelGroup(productTypes: ["iPad15,5"], numbers: ["us": "A3268", "jp": "A3268", "tw": "A3268", "hk": "A3268", "sg": "A3268", "uk": "A3268", "de": "A3268"]),
    MGRegionModelGroup(productTypes: ["iPad15,6"], numbers: ["us": "A3269", "jp": "A3269", "tw": "A3269", "hk": "A3269", "sg": "A3269", "uk": "A3269", "de": "A3269"]),
    MGRegionModelGroup(productTypes: ["iPad16,1"], numbers: ["us": "A2993", "jp": "A2993", "tw": "A2993", "hk": "A2993", "sg": "A2993", "uk": "A2993", "de": "A2993"]),
    MGRegionModelGroup(productTypes: ["iPad16,2"], numbers: ["us": "A2995", "jp": "A2995", "tw": "A2995", "hk": "A2995", "sg": "A2995", "uk": "A2995", "de": "A2995"]),
    MGRegionModelGroup(productTypes: ["iPad16,3"], numbers: ["us": "A2836", "jp": "A2836", "tw": "A2836", "hk": "A2836", "sg": "A2836", "uk": "A2836", "de": "A2836"]),
    MGRegionModelGroup(productTypes: ["iPad16,4"], numbers: ["us": "A2837", "jp": "A2837", "tw": "A2837", "hk": "A2837", "sg": "A2837", "uk": "A2837", "de": "A2837"]),
    MGRegionModelGroup(productTypes: ["iPad16,5"], numbers: ["us": "A2925", "jp": "A2925", "tw": "A2925", "hk": "A2925", "sg": "A2925", "uk": "A2925", "de": "A2925"]),
    MGRegionModelGroup(productTypes: ["iPad16,6"], numbers: ["us": "A2926", "jp": "A2926", "tw": "A2926", "hk": "A2926", "sg": "A2926", "uk": "A2926", "de": "A2926"]),
    // iPad 2025-2026 models (iPad A16, iPad Air M4, iPad Pro M5, iPad mini A20 Pro)
    MGRegionModelGroup(productTypes: ["iPad15,7"], numbers: ["us": "A3354", "jp": "A3354", "tw": "A3354", "hk": "A3354", "sg": "A3354", "uk": "A3354", "de": "A3354"]),
    MGRegionModelGroup(productTypes: ["iPad15,8"], numbers: ["us": "A3355", "jp": "A3355", "tw": "A3355", "hk": "A3355", "sg": "A3355", "uk": "A3355", "de": "A3355"]),
    MGRegionModelGroup(productTypes: ["iPad16,8"], numbers: ["us": "A3459", "jp": "A3459", "tw": "A3459", "hk": "A3459", "sg": "A3459", "uk": "A3459", "de": "A3459"]),
    MGRegionModelGroup(productTypes: ["iPad16,9"], numbers: ["us": "A3460", "jp": "A3460", "tw": "A3460", "hk": "A3460", "sg": "A3460", "uk": "A3460", "de": "A3460"]),
    MGRegionModelGroup(productTypes: ["iPad16,10"], numbers: ["us": "A3461", "jp": "A3461", "tw": "A3461", "hk": "A3461", "sg": "A3461", "uk": "A3461", "de": "A3461"]),
    MGRegionModelGroup(productTypes: ["iPad16,11"], numbers: ["us": "A3462", "jp": "A3462", "tw": "A3462", "hk": "A3462", "sg": "A3462", "uk": "A3462", "de": "A3462"]),
    MGRegionModelGroup(productTypes: ["iPad17,1"], numbers: ["us": "A3357", "jp": "A3357", "tw": "A3357", "hk": "A3357", "sg": "A3357", "uk": "A3357", "de": "A3357"]),
    MGRegionModelGroup(productTypes: ["iPad17,2"], numbers: ["us": "A3358", "jp": "A3358", "tw": "A3358", "hk": "A3358", "sg": "A3358", "uk": "A3358", "de": "A3358"]),
    MGRegionModelGroup(productTypes: ["iPad17,3"], numbers: ["us": "A3360", "jp": "A3360", "tw": "A3360", "hk": "A3360", "sg": "A3360", "uk": "A3360", "de": "A3360"]),
    MGRegionModelGroup(productTypes: ["iPad17,4"], numbers: ["us": "A3361", "jp": "A3361", "tw": "A3361", "hk": "A3361", "sg": "A3361", "uk": "A3361", "de": "A3361"]),
    MGRegionModelGroup(productTypes: ["iPad19,1"], numbers: ["us": "A3595", "jp": "A3595", "tw": "A3595", "hk": "A3595", "sg": "A3595", "uk": "A3595", "de": "A3595"]),
    MGRegionModelGroup(productTypes: ["iPad19,2"], numbers: ["us": "A3596", "jp": "A3596", "tw": "A3596", "hk": "A3596", "sg": "A3596", "uk": "A3596", "de": "A3596"]),
]

/// RegulatoryModelNumber for the given target region, looked up by ProductType first,
/// then by the device's original (factory) regulatory model number.
/// US keeps the original usRegulatoryModelNumber (which also covers iPads);
/// other regions return nil when the model has no mapping (e.g. base iPhone 18),
/// in which case the caller leaves the factory regulatory model untouched.
func regionalRegulatoryModelNumber(region: MGTargetRegion, productType: String, originalRegModel: String = "") -> String? {
    if region == .us {
        return usRegulatoryModelNumber(productType: productType, originalRegModel: originalRegModel)
    }
    for group in mgRegionModelGroups {
        if group.productTypes.contains(productType) || (!originalRegModel.isEmpty && group.numbers.values.contains(originalRegModel)) {
            return group.numbers[region.rawValue]
        }
    }
    return nil
}

/// Maps Mainland China hardware ProductType back to factory Mainland China (CH/A) RegulatoryModelNumber
/// when OriginalGestalt.plist was previously polluted with a US regulatory model by an external tool.
func chinaRegulatoryModelNumber(productType: String) -> String? {
    let chinaMap: [String: String] = [
        // iPhone 12 / SE Series
        "iPhone12,8": "A2298",
        "iPhone13,1": "A2400",
        "iPhone13,2": "A2404",
        "iPhone13,3": "A2408",
        "iPhone13,4": "A2412",
        // iPhone 13 / SE Series
        "iPhone14,2": "A2639",
        "iPhone14,3": "A2644",
        "iPhone14,4": "A2629",
        "iPhone14,5": "A2634",
        "iPhone14,6": "A2785",
        // iPhone 14 Series
        "iPhone14,7": "A2884",
        "iPhone14,8": "A2888",
        "iPhone15,2": "A2892",
        "iPhone15,3": "A2896",
        // iPhone 15 Series
        "iPhone15,4": "A3092",
        "iPhone15,5": "A3096",
        "iPhone16,1": "A3104",
        "iPhone16,2": "A3108",
        // iPhone 16 / 16e Series
        "iPhone17,1": "A3294",
        "iPhone17,2": "A3297",
        "iPhone17,3": "A3288",
        "iPhone17,4": "A3291",
        "iPhone17,5": "A3410",
        // iPhone 17 / Air / 17e Series
        // NOTE: iPhone 17 / 17 Pro / 17 Pro Max China numbers are A3521 / A3524 / A3527 per Apple's page;
        // A3520 / A3523 / A3526 are the "other countries and regions" numbers, not China.
        "iPhone18,1": "A3524",
        "iPhone18,2": "A3527",
        "iPhone18,3": "A3521",
        "iPhone18,4": "A3518",
        "iPhone18,5": "A3635",
        // iPhone 18 / Duo Series
        "iPhone19,2": "A3715", "iPhone19,6": "A3715",
        "iPhone19,3": "A3718", "iPhone19,7": "A3718",
        "iPhone19,4": "A3721", "iPhone19,8": "A3721",
        // iPad (cellular models only; Wi-Fi models have no China variant)
        "iPad13,5": "A2460", "iPad13,6": "A2460", "iPad13,7": "A2460",
        "iPad13,9": "A2462", "iPad13,10": "A2462", "iPad13,11": "A2462",
        "iPad13,17": "A2591",
        "iPad14,4": "A2762",
        "iPad14,6": "A2766",
        "iPad14,9": "A2904",
        "iPad14,11": "A2900",
        "iPad15,4": "A3270",
        "iPad15,6": "A3271",
        "iPad16,2": "A2996",
        "iPad16,4": "A3006",
        "iPad16,6": "A3007",
        // iPad 2025-2026 models (cellular only)
        "iPad15,8": "A3356",
        "iPad16,9": "A3463",
        "iPad16,11": "A3464",
        "iPad17,2": "A3359",
        "iPad17,4": "A3362",
        "iPad19,2": "A3597"
    ]
    return chinaMap[productType]
}

// device info getters
// HD - hardware device
func isDynamIslandHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices = ["iPhone15,2", "iPhone15,3", "iPhone15,4", "iPhone15,5", "iPhone16,1", "iPhone16,2", "iPhone17,3", "iPhone17,4", "iPhone17,1", "iPhone17,2", "iPhone17,5", "iPhone18,3", "iPhone18,1", "iPhone18,2", "iPhone18,4", "iPhone18,5"]
    return hdDevices.contains(m) || m.hasPrefix("iPhone19,")
}

func isAODHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices = ["iPhone15,2", "iPhone15,3", "iPhone16,1", "iPhone16,2", "iPhone17,1", "iPhone17,2", "iPhone18,1", "iPhone18,2", "iPhone18,3", "iPhone18,4"]
    return hdDevices.contains(m) || m.hasPrefix("iPhone19,")
}

func isChargeLimitHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices = ["iPhone15,4", "iPhone15,5", "iPhone16,1", "iPhone16,2", "iPhone17,3", "iPhone17,4", "iPhone17,1", "iPhone17,2", "iPhone17,5", "iPhone18,3", "iPhone18,1", "iPhone18,2", "iPhone18,4", "iPhone18,5", "iPad16,1", "iPad16,2", "iPad15,7", "iPad15,8", "iPad14,8", "iPad14,9", "iPad14,10", "iPad14,11", "iPad15,3", "iPad15,4", "iPad15,5", "iPad15,6", "iPad16,8", "iPad16,9", "iPad16,10", "iPad16,11", "iPad16,3", "iPad16,4", "iPad16,5", "iPad16,6", "iPad17,1", "iPad17,2", "iPad17,3", "iPad17,4", "iPad19,1", "iPad19,2"]
    return hdDevices.contains(m) || m.hasPrefix("iPhone19,")
}

func isBootChimeHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices = ["iPhone14,7", "iPhone14,8", "iPhone15,2", "iPhone15,3", "iPhone15,4", "iPhone15,5", "iPhone16,1", "iPhone16,2", "iPhone17,3", "iPhone17,4", "iPhone17,1", "iPhone17,2", "iPhone17,5", "iPhone18,1", "iPhone18,2", "iPhone18,3", "iPhone18,4", "iPhone18,5"]
    return hdDevices.contains(m) || m.hasPrefix("iPhone19,")
}

func isHomeButtonHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices: [String] = ["iPhone12,8", "iPhone14,6"]
    return hdDevices.contains(m)
}

// fun...
func isAppleIntellHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices = ["iPhone16,1", "iPhone16,2", "iPhone17,3", "iPhone17,4", "iPhone17,1", "iPhone17,2", "iPhone17,5", "iPhone18,3", "iPhone18,1", "iPhone18,2", "iPhone18,4", "iPhone18,5", "iPad16,1", "iPad16,2", "iPad13,16", "iPad13,17", "iPad13,4", "iPad13,5", "iPad13,6", "iPad13,7", "iPad13,8", "iPad13,9", "iPad13,10", "iPad13,11", "iPad14,3", "iPad14,4", "iPad14,5", "iPad14,6", "iPad14,8", "iPad14,9", "iPad14,10", "iPad14,11", "iPad15,3", "iPad15,4", "iPad15,5", "iPad15,6", "iPad16,3", "iPad16,4", "iPad16,5", "iPad16,6", "iPad16,8", "iPad16,9", "iPad16,10", "iPad16,11", "iPad17,1", "iPad17,2", "iPad17,3", "iPad17,4", "iPad19,1", "iPad19,2"]
    return hdDevices.contains(m) || m.hasPrefix("iPhone19,")
}

func isAudioIntellFirmwareSupported() -> Bool {
    if case .success(let layout) = MGCacheDataLayout.resolveFromLoadedLibrary(),
       layout.slotIndex(forKey: MGKey.audioIntell) != nil {
        return true
    }
    return mgQueryLiveRaw(forKey: MGKey.audioIntell) != nil
}

func isAdvAppleIntellFirmwareSupported() -> Bool {
    if case .success(let layout) = MGCacheDataLayout.resolveFromLoadedLibrary() {
        return MGKey.advAppIntellKeys.contains { layout.slotIndex(forKey: $0) != nil }
    }
    return MGKey.advAppIntellKeys.contains { mgQueryLiveRaw(forKey: $0) != nil }
}

func isNativeAudioIntellHD() -> Bool {
    let m = currentOriginalMachineName()
    if m.hasPrefix("iPhone") || m.hasPrefix("iPad") {
        return false
    }
    if let ogDict = NSDictionary(contentsOf: MGURL.savedGestaltURL),
       case .success((let layout, _)) = MGCacheDataCoordinator.shared.resolveValidated(for: ogDict),
       layout.slotIndex(forKey: MGKey.audioIntell) != nil {
        return MGCacheDataCoordinator.shared.originalSlotValue(forKey: MGKey.audioIntell, layout: layout, savedOriginalDict: ogDict) == true
    }
    return false
}

func isNativePersonalTranslatorHD() -> Bool {
    guard isAppleIntellHD() else { return false }
    let m = currentOriginalMachineName()
    if case .success(let layout) = MGCacheDataCoordinator.shared.libraryLayout() {
        guard let slotIdx = layout.slotIndex(forKey: MGKey.personalTranslator) else {
            return false
        }
        // All native Apple Intelligence iPhones (iPhone 15 Pro through iPhone 18 Pro Max) have
        // Personal Translator (slot #266) enabled in factory CacheData; never let a polluted
        // backup or UserDefaults baseline downgrade it to false.
        if m.hasPrefix("iPhone") {
            return true
        }
        if let ogDict = NSDictionary(contentsOf: MGURL.savedGestaltURL),
           case .success(let savedData) = layout.validatePlist(ogDict),
           layout.validateSingleBooleanSlot(slotIdx, in: savedData) {
            return savedData[slotIdx * 8] == 1
        }
        return true
    }
    return m.hasPrefix("iPhone") || isAppleIntellHD()
}

func isAdvAISlotNativeTrue(_ key: String, layout: MGCacheDataLayout, savedOrig: NSDictionary?) -> Bool {
    let m = currentOriginalMachineName()
    // Ground-truth verified via MGInspector on live iPhone 18 Pro Max (iPhone19,7) & iPhone 15 Pro Max (iPhone16,2) running iOS 27:
    // - rb2tKZxlj0Gm2tBmUQSLqQ (Audio Intelligence, slot #178) is natively FALSE (0x00) on iPhone/iPad,
    //   and forcing it to 1 breaks Photos High-Quality Clean Up ("消除此照片时出错。请稍后再试。").
    // - M1n2sAqf33NAOgZRGxQYBA (Personal Translator, slot #266) IS natively TRUE (0x01) on all native Apple Intelligence iPhones
    //   in factory OriginalGestalt.plist; forcing it to 0 breaks GenerativeModels / Photos Cloud Tools & Camera Siri in 0ms.
    if key == MGKey.audioIntell && (m.hasPrefix("iPhone") || m.hasPrefix("iPad")) {
        return false
    }
    if key == MGKey.personalTranslator {
        guard isAppleIntellHD(), let slotIdx = layout.slotIndex(forKey: key) else { return false }
        if m.hasPrefix("iPhone") {
            return true
        }
        if let savedOrig,
           case .success(let savedData) = layout.validatePlist(savedOrig),
           layout.validateSingleBooleanSlot(slotIdx, in: savedData) {
            return savedData[slotIdx * 8] == 1
        }
        return true
    }
    return MGCacheDataCoordinator.shared.originalSlotValue(forKey: key, layout: layout, savedOriginalDict: savedOrig) ?? false
}

/// Returns true only on models equipped with the 4-microphone spatial audio array (iPhone 16 series and newer 4-mic hardware).
/// Pre-iPhone 16 3-mic models (e.g. iPhone 15 Pro) expose a broken "录音室 (Studio)" option in Voice Memos if forced on.
func isSpatialAudioRecHD() -> Bool {
    if case .success(let layout) = MGCacheDataCoordinator.shared.libraryLayout(),
       let slotIdx = layout.slotIndex(forKey: MGKey.spatialAudioRec) {
        if let ogDict = NSDictionary(contentsOf: MGURL.savedGestaltURL) {
            if let val = MGCacheDataCoordinator.shared.originalSlotValue(forKey: MGKey.spatialAudioRec, layout: layout, savedOriginalDict: ogDict) {
                return val
            }
            if let ogData = ogDict["CacheData"] as? Data,
               ogData.count == layout.byteCount,
               layout.validateSingleBooleanSlot(slotIdx, in: ogData) {
                return ogData[slotIdx * 8] == 1
            }
        }
        if let recorded = MGCacheDataCoordinator.shared.originalSlotValue(forKey: MGKey.spatialAudioRec, layout: layout, savedOriginalDict: nil) {
            return recorded
        }
    }
    let m = currentOriginalMachineName()
    let fourMicPhones = [
        "iPhone17,1", "iPhone17,2", "iPhone17,3", "iPhone17,4", "iPhone17,5",
        "iPhone18,1", "iPhone18,2", "iPhone18,3", "iPhone18,5"
    ]
    return fourMicPhones.contains(m) || m.hasPrefix("iPhone19,")
}

func isLiveAdvAIConflictActive() -> Bool {
    if isAdvAppleIntellHD() {
        return false
    }
    if case .success(let layout) = MGCacheDataCoordinator.shared.libraryLayout() {
        if layout.slotIndex(forKey: MGKey.personalTranslator) != nil,
           let livePT = mgQueryLiveBool(forKey: MGKey.personalTranslator),
           livePT != isNativePersonalTranslatorHD() {
            return true
        }
        if layout.slotIndex(forKey: MGKey.audioIntell) != nil,
           let liveAI = mgQueryLiveBool(forKey: MGKey.audioIntell),
           liveAI != isNativeAudioIntellHD() {
            return true
        }
        return false
    }
    let nativePersonalTranslator = isNativePersonalTranslatorHD()
    let nativeAudioIntell = isNativeAudioIntellHD()
    if let livePT = mgQueryLiveBool(forKey: MGKey.personalTranslator), livePT != nativePersonalTranslator {
        return true
    }
    if let liveAI = mgQueryLiveBool(forKey: MGKey.audioIntell), liveAI != nativeAudioIntell {
        return true
    }
    return false
}

func isAdvAppleIntellHD() -> Bool {
    let m = currentOriginalMachineName()
    if m.hasPrefix("iPhone") || m.hasPrefix("iPad") {
        return false
    }
    if GestaltStore.shared.isSlotRulesNativeSatisfied(MGKey.advAppIntellRules) {
        return true
    }
    if let ogDict = NSDictionary(contentsOf: MGURL.savedGestaltURL),
       case .success((let layout, _)) = MGCacheDataCoordinator.shared.resolveValidated(for: ogDict) {
        let presentKeys = MGKey.advAppIntellKeys.filter { layout.slotIndex(forKey: $0) != nil }
        if !presentKeys.isEmpty,
           presentKeys.allSatisfy({ MGCacheDataCoordinator.shared.originalSlotValue(forKey: $0, layout: layout, savedOriginalDict: ogDict) == true }) {
            return true
        }
    }
    return false
}

func isCrashDectHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices = ["iPhone14,7", "iPhone14,8", "iPhone15,2", "iPhone15,3", "iPhone15,4", "iPhone15,5", "iPhone16,1", "iPhone16,2", "iPhone17,3", "iPhone17,4", "iPhone17,1", "iPhone17,2", "iPhone17,5", "iPhone18,3", "iPhone18,1", "iPhone18,2", "iPhone18,4", "iPhone18,5"]
    return hdDevices.contains(m) || m.hasPrefix("iPhone19,")
}

func isPWMHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices = ["iPhone18,3", "iPhone18,1", "iPhone18,2", "iPhone18,4"]
    return hdDevices.contains(m) || m.hasPrefix("iPhone19,")
}

func isCamControlHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices = ["iPhone17,3", "iPhone17,4", "iPhone17,1", "iPhone17,2", "iPhone18,3", "iPhone18,1", "iPhone18,2", "iPhone18,4"]
    return hdDevices.contains(m) || m.hasPrefix("iPhone19,")
}

func isActionButtonHD() -> Bool {
    let m = currentOriginalMachineName()
    let hdDevices = ["iPhone16,1", "iPhone16,2", "iPhone17,3", "iPhone17,4", "iPhone17,1", "iPhone17,2", "iPhone17,5", "iPhone18,3", "iPhone18,1", "iPhone18,2", "iPhone18,4", "iPhone18,5"]
    return hdDevices.contains(m) || m.hasPrefix("iPhone19,")
}

/// Returns `true` on models that natively expose Battery Cycle Count & Manufacture Date in Settings since iOS/iPadOS 17.4+.
func isNativeBatteryCycleInfoHD() -> Bool {
    let m = currentOriginalMachineName()
    if m == "iPhone15,4" || m == "iPhone15,5" {
        return true
    }
    if m.hasPrefix("iPhone"),
       let majorStr = m.dropFirst("iPhone".count).split(separator: ",").first,
       let major = Int(majorStr), major >= 16 {
        return true
    }
    let modernIPads: Set<String> = [
        "iPad14,8", "iPad14,9", "iPad14,10", "iPad14,11",
        "iPad15,3", "iPad15,4", "iPad15,5", "iPad15,6", "iPad15,7", "iPad15,8"
    ]
    if modernIPads.contains(m) {
        return true
    }
    if m.hasPrefix("iPad"),
       let majorStr = m.dropFirst("iPad".count).split(separator: ",").first,
       let major = Int(majorStr), major >= 16 {
        return true
    }
    return false
}

// MARK: - System Config Reset (moved from ConfigView.swift, view deleted)

enum CNURL {
    static var sharedDevConfig = FSURL.configProfiles.appendingPathComponent("SharedDeviceConfiguration.plist")
    static var cloudConfig = FSURL.configProfiles.appendingPathComponent("CloudConfigurationDetails.plist")
    static var cloudConfigBackup = URL.documentsDirectory.appendingPathComponent("OriginalCloudConfigurationDetails.plist")
}

private func mgIsGenuineMDMCloudConfig(_ dict: NSDictionary) -> Bool {
    let mdmKeys = [
        "ConfigurationSource",
        "PostSetupProfileWasInstalled",
        "AwaitDeviceConfigured",
        "CloudConfigurationUIComplete",
        "ConfigurationURL",
        "AnchorCertificates",
        "SupervisorHostCertificates"
    ]
    for key in mdmKeys where dict[key] != nil {
        return true
    }
    let allKeys = Set(dict.allKeys.compactMap { $0 as? String })
    let fakeOnlyKeys: Set<String> = ["IsSupervised", "OrganizationName"]
    return !allKeys.subtracting(fakeOnlyKeys).isEmpty
}

func mgResetSystemConfigSafely() throws {
    if !fm.isWritableFile(atPath: FSURL.configProfiles.path) {
        _ = wq.grantAccess(path: FSURL.configProfiles.path)
    }
    if fm.fileExists(atPath: CNURL.sharedDevConfig.path) {
        try fm.removeItem(at: CNURL.sharedDevConfig)
    }
    let originallyExisted = UserDefaults.standard.bool(forKey: "cn_cloud_config_originally_existed")
    if originallyExisted,
       fm.fileExists(atPath: CNURL.cloudConfigBackup.path),
       let backupDict = NSDictionary(contentsOf: CNURL.cloudConfigBackup),
       mgIsGenuineMDMCloudConfig(backupDict) {
        let backupData = try Data(contentsOf: CNURL.cloudConfigBackup)
        if fm.fileExists(atPath: CNURL.cloudConfig.path) {
            let res = writeFileAtomically(backupData, to: CNURL.cloudConfig)
            if !res.0 { throw res.1 }
        } else {
            try backupData.write(to: CNURL.cloudConfig, options: .atomic)
        }
    } else if fm.fileExists(atPath: CNURL.cloudConfig.path) {
        if let currentDict = NSDictionary(contentsOf: CNURL.cloudConfig),
           !mgIsGenuineMDMCloudConfig(currentDict) {
            // Remove fake supervision plist left by older Gestalt versions (SEC-M4-01)
            try fm.removeItem(at: CNURL.cloudConfig)
            try? fm.removeItem(at: CNURL.cloudConfigBackup)
            UserDefaults.standard.set(false, forKey: "cn_cloud_config_originally_existed")
        } else if !originallyExisted {
            try fm.removeItem(at: CNURL.cloudConfig)
        }
    }
}

// MARK: - Keypad Cache Reset (moved from KeypadManager.swift, view deleted)

private let mgKeypadKeyFragments = ["-1-", "-2-A B C", "-3-D E F", "-4-G H I", "-5-J K L", "-6-M N O", "-7-P Q R S", "-8-T U V", "-9-W X Y Z", "-*-", "-0-+", "-#-"]
private let mgKeypadFileSuffixes = ["--mask.png", "--white.png", "-hi-mask.png", "-hi-white.png", "--white-bold.png", "--mask-bold.png"]

private func mgKeypadFileRegCode(base: String) -> String {
    if !base.isEmpty {
        let tpURL = URL(fileURLWithPath: base).appendingPathComponent("Library/Caches/TelephonyUI-10")
        if let tpURLs = try? fm.contentsOfDirectory(at: tpURL, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) {
            for fileURL in tpURLs where fileURL.pathExtension.lowercased() == "png" {
                let split = fileURL.lastPathComponent.split(separator: "-").map { String($0) }
                if let first = split.first, !first.isEmpty, first != "other" {
                    UserDefaults.standard.set(first, forKey: "kpDetectedFileRegCode")
                    return first
                }
            }
        }
    }
    if let cached = UserDefaults.standard.string(forKey: "kpDetectedFileRegCode"), !cached.isEmpty, cached != "other" {
        return cached
    }
    return "other"
}

func mgResetKeypadCaches() -> Bool {
    do {
        var base = UserDefaults.standard.value(forKey: "mpContainerPath") as? String ?? ""
        if base.isEmpty {
            base = fsHandlers.getContainerPath(forMatch: "com.apple.mobilephone")
            if !base.isEmpty {
                UserDefaults.standard.set(base, forKey: "mpContainerPath")
            }
        }
        guard !base.isEmpty, wq.grantAccess(path: base).0 else { return false }
        let filesURL = URL(fileURLWithPath: base).appendingPathComponent("Library/Caches/TelephonyUI-10")
        let targetPrefix = mgKeypadFileRegCode(base: base)
        var targetNames = Set<String>()
        for fragment in mgKeypadKeyFragments {
            for suffix in mgKeypadFileSuffixes {
                targetNames.insert(targetPrefix + fragment + suffix)
                targetNames.insert("other" + fragment + suffix)
            }
        }
        if fm.fileExists(atPath: filesURL.path) {
            _ = wq.grantAccess(path: filesURL.path)
            let files = try fm.contentsOfDirectory(at: filesURL, includingPropertiesForKeys: [])
            for fileURL in files where targetNames.contains(fileURL.lastPathComponent) {
                try fm.removeItem(at: fileURL)
            }
        }
        return true
    } catch {
        print("(kp) failed to reset keypad items: \(error.localizedDescription)")
    }
    return false
}
