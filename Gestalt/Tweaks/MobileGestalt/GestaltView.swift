//
//  GestaltView.swift
//  Gestalt
//
//  Created by lunginspector on 8/14/26.
//

import SwiftUI

import UniformTypeIdentifiers

struct GestaltView: View {
    @EnvironmentObject private var mgr: GestaltManager
    @StateObject private var store = GestaltStore.shared
    @AppStorage("mgOverrideGates") private var mgOverrideGates = false
    @AppStorage("mgWriteAtomically") private var mgWriteAtomically = true
    @AppStorage("autoRespring") var autoRespring = false
    @AppStorage("hasShownSheet") private var hasShownSheet = false
    @Environment(\.dismiss) private var dismiss
    
    @State private var mgSubtype = 0
    @State private var mgOgSubtype = 0
    @State private var mgOgDeviceName = ""
    @State private var mgEnableDeviceName = false
    @AppStorage("mgDeviceName") private var mgDeviceName = ""
    @AppStorage("ogMachineName") private var ogMachineName = ""
    @AppStorage("mgCustKeyArray") var customKeys: [MGCustomKey] = []
    @State private var mgProductType = ""
    
    @State private var showInfoSheet = false
    @State private var pendingPreviewAfterInfoSheet = false
    @State private var idiotButtonTimerComplete = false
    @State private var mgBaselineDict: NSDictionary = [:]
    @State private var diffPreviewPayload: MGDiffPreviewPayload? = nil
    @State private var hasLoadedInitialData = false
    @State private var hasPromptedBuildMismatch = false
    @State private var hasWriteAccess = false

    // “应用”按钮只在页面配置与磁盘缓存不一致时显示：把候选字典与加载时的基线做 diff；
    // 开关打开又关回原样时 diff 为空，按钮自动隐藏。
    private var hasPendingChanges: Bool {
        guard hasLoadedInitialData, mgBaselineDict.count > 0 else { return false }
        guard let candidate = try? buildCandidateDict() else { return true }
        return !mgComputeDiff(from: mgBaselineDict, to: candidate).isEmpty
    }

    private struct MGDiffPreviewPayload: Identifiable {
        let id = UUID()
        let diffs: [MGDiffItem]
        let candidate: NSMutableDictionary
    }
    
    var body: some View {
        List {
                if isWorseQueryPatchedOS() {
                    Section {
                        CompactAlert(
                            title: LocalizationManager.isEnglish
                                ? "worse_query Patched on This iOS Build"
                                : "当前系统版本已封堵 worse_query 漏洞",
                            symbol: "exclamationmark.octagon.fill",
                            text: LocalizationManager.isEnglish
                                ? "Apple patched worse_query in iOS 27.3 beta 2+ (and 26.7.3+). System/MobileGestalt writes are unavailable on this OS build. Highest supported version is iOS 27.3 beta 1, and iOS 27.2.1 is recommended."
                                : "Apple 已于 iOS 27.3 beta 2+（及 26.7.3+）封堵 worse_query 沙盒漏洞，当前系统无法写入 MobileGestalt 或跨容器修改文件。最高仅支持至 iOS 27.3 beta 1，强烈建议停留在 iOS 27.2.1。",
                            color: .red
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }

                if isRunningInLiveContainer() {
                    Section {
                        CompactAlert(
                            title: LocalizationManager.isEnglish
                                ? "Running Inside LiveContainer"
                                : "检测到当前运行在 LiveContainer 内",
                            symbol: "shippingbox.circle.fill",
                            text: LocalizationManager.isEnglish
                                ? "Currently running inside LiveContainer: if container authorization fails, please check host App Group configuration in LiveContainer's app settings, or install as a standalone sideloaded app."
                                : "当前运行在 LiveContainer 内，若遇到容器授权失败，请在 LiveContainer 应用设置中检查宿主 App Group 配置，或使用独立侧载安装。",
                            color: .blue
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }

                Section {
                    HStack {
                        Text("本机型号")
                            .font(.body)
                        Spacer()
                        Text(machineName())
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("型号名称")
                            .font(.body)
                        Spacer()
                        Text(marketingModelName())
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("系统版本")
                            .font(.body)
                        Spacer()
                        Text("iOS \(UIDevice.current.systemVersion)")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Picker("目标地区", selection: store.mgTargetRegionBinding()) {
                        ForEach(MGTargetRegion.allCases) { region in
                            Text(region.displayName).tag(region)
                        }
                    }
                    PlainToggle(L("更改地区"), isOn: store.mgRegionCodeBinding())
                    PlainToggle(L("更改销售地区和监管代码"), isOn: store.mgSalesRegionAndRegModelBinding())
                    HStack {
                        Text("更改结果")
                        Spacer()
                        Text(store.regionModifyResultText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    let greenTeaReady = store.canModifyGreenTeaCache()
                    let wapiReady = store.canModifyWapiCache()

                    PlainToggle(L("解除国行eSIM限制"), isOn: store.mgChinaRestrictionCacheBinding())
                        .disabled(!greenTeaReady)

                    PlainToggle(L("无线局域网显示为Wi-Fi"), isOn: store.mgWapiWifiBinding())
                        .disabled(!wapiReady)
                }

                Section {
                    Button("清除并重建缓存") {
                        Alertinator.shared.alert(title: L("确定要彻底重建 MobileGestalt 缓存吗？"), body: MGMsg.mgReset, actionLabel: L("确认重建"), action: {
                            switch mgExecuteCleanCacheRebuild() {
                            case .success:
                                Alertinator.shared.alert(title: L("已准备缓存重建！"), body: MGMsg.mgResetComp, showCancel: false, actionLabel: L("退出并手动重启"), action: { exitinator() })
                            case .failure(let err):
                                Alertinator.shared.alert(title: L("重建缓存失败！"), body: err.localizedDescription)
                            }
                        })
                    }
                    .foregroundStyle(.black)
                    .disabled(!hasWriteAccess && !weOnADebugBuild)
                    Button("重新生成原始备份") {
                        Alertinator.shared.alert(title: L("警告！"), body: MGMsg.mgResetSavWarn, actionLabel: L("确认覆盖"), action: {
                            try? fm.removeItem(at: MGURL.savedGestaltURL)
                            try? fm.removeItem(at: MGURL.savedGestaltSHA256URL)
                            try? fm.removeItem(at: MGURL.systemVaultGestaltURL)
                            try? fm.removeItem(at: MGURL.systemVaultSHA256URL)
                            MGCacheDataCoordinator.shared.clearRecordedBaselines()
                            GestaltStore.shared.needsGestaltReload = true
                        })
                    }
                    .foregroundStyle(.black)
                    Button {
                        promptGestaltFactoryRestore()
                    } label: {
                        HStack(spacing: 8) {
                            Text("一键恢复原始配置")
                            Text("已双重安全备份")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(Color.blue.opacity(0.18))
                                )
                                .foregroundStyle(Color.blue)
                            Spacer()
                        }
                    }
                    .foregroundStyle(.black)
                    .disabled(!hasWriteAccess && !weOnADebugBuild)
                }
            }
            .listSectionSpacing(16)
            .environment(\.defaultMinListRowHeight, 40)
            .navigationTitle("Gestalt")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if hasPendingChanges {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("应用", role: .adaptiveConfirm) {
                            if !hasShownSheet {
                                Alertinator.shared.runWhenPresentationIdle {
                                    showInfoSheet = true
                                }
                            } else {
                                prepareApplyPreview()
                            }
                        }
                        .disabled(!hasWriteAccess && !weOnADebugBuild)
                    }
                }
            }
            .sheet(isPresented: $showInfoSheet, onDismiss: {
                if pendingPreviewAfterInfoSheet {
                    pendingPreviewAfterInfoSheet = false
                    prepareApplyPreview(isFromSheet: true)
                }
            }) {
                NavigationStack {
                    VStack {
                        InfoSheet(title: L("使用前必读")) {
                            InfoSheetCell(title: L("重要风险提示！"), symbol: "exclamationmark.triangle.fill", context: MGMsg.support)
                                .modifier(SectionPlatter())
                            InfoSheetCell(title: L("Apple 智能与机型伪装"), symbol: "apple.intelligence", context: MGMsg.spoofAI)
                            InfoSheetCell(title: L("iPadOS 界面模式"), symbol: "ipad", context: MGMsg.ipadOS)
                            InfoSheetCell(title: L("解除地区限制（国行解锁）"), symbol: "map", context: MGMsg.regionUnlockPrompt(region: store.preferredTargetRegion, productType: originalHardwareProductType()))
                        } button: {
                            Button(idiotButtonTimerComplete ? L("我已知晓，查看变更预览") : L("请阅读上方提示（4 秒）...")) {
                                hasShownSheet = true
                                idiotButtonTimerComplete = false
                                pendingPreviewAfterInfoSheet = true
                                showInfoSheet = false
                            }
                            .buttonStyle(ConfirmButtonStyle())
                            .padding(.horizontal, 30)
                            .padding(.bottom, device.userInterfaceIdiom == .pad ? 25 : 0)
                            .disabled(!idiotButtonTimerComplete)
                        }
                    }
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                            idiotButtonTimerComplete = true
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("取消") {
                                pendingPreviewAfterInfoSheet = false
                                showInfoSheet = false
                                idiotButtonTimerComplete = false
                            }
                        }
                    }
                }
            }
            .sheet(item: $diffPreviewPayload) { payload in
                NavigationStack {
                    List {
                        Section {
                            ForEach(payload.diffs) { item in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.label)
                                        .font(.subheadline.weight(.semibold))
                                    Text(item.keyPath)
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                    HStack(alignment: .top, spacing: 6) {
                                        Text("修改前：")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text(item.beforeText)
                                            .font(.system(.caption, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                    HStack(alignment: .top, spacing: 6) {
                                        Text("修改后：")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(Color.accentColor)
                                        Text(item.afterText)
                                            .font(.system(.caption, design: .monospaced).weight(.semibold))
                                            .foregroundStyle(.primary)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        } header: {
                            Text("共 \(payload.diffs.count) 项键值变更")
                        } footer: {
                            Text("点击“确认写入”后将自动备份当前缓存、执行原位写入并进行完整读回校验；若校验异常将自动回滚原文件。")
                        }
                    }
                    .navigationTitle("变更对比预览")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("取消") {
                                diffPreviewPayload = nil
                            }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("确认写入") {
                                let candidate = payload.candidate
                                diffPreviewPayload = nil
                                mgCommit(candidate)
                            }
                            .fontWeight(.semibold)
                        }
                    }
                }
            }
            .onAppear {
                if ogMachineName.isEmpty {
                    ogMachineName = machineName()
                }
                let isWritable = fm.isWritableFile(atPath: MGURL.fsGestaltURL.path)
                if isWritable {
                    hasWriteAccess = true
                } else {
                    let res = wq.grantAccess(path: MGURL.fsGestaltURL.deletingLastPathComponent().path)
                    hasWriteAccess = res.0 || fm.isWritableFile(atPath: MGURL.fsGestaltURL.path)
                    if !hasWriteAccess {
                        if res.1 == -1 {
                            Alertinator.shared.alert(
                                title: L("缺少 App Group 签名权限（result: -1）"),
                                body: L("当前侧载签名工具剥离了 App Group 容器权限，导致只能读取而无法写入 MobileGestalt。\n\n请更换保留 App Groups 能力的工具重新签名安装（免费个人自签推荐 SideStore / AltStore / Impactor / iLoader；证书重签请确保描述文件勾选了 App Groups 权限，切勿使用默认剥离权限的 Sideloadly 免费签）。")
                            )
                        } else {
                            Alertinator.shared.alert(title: L("获取 MobileGestalt 写入权限失败！"), body: L("错误码：\(res.1)（\(res.2)）。修改将无法保存生效，请尝试重启本应用后再试。"))
                        }
                    }
                }
                if store.needsGestaltReload {
                    store.needsGestaltReload = false
                    hasLoadedInitialData = true
                    store.mgCurrentDict = mgLoadData()
                } else if !hasLoadedInitialData {
                    hasLoadedInitialData = true
                    store.mgCurrentDict = mgLoadData()
                }
            }
    }

    @ViewBuilder
    private func isCurrentGestaltUnmodifiedComparedToOriginal(currentDict: NSDictionary, ogDict: NSDictionary) -> Bool {
        let curExtra = currentDict["CacheExtra"] as? NSDictionary ?? [:]
        let ogExtra = ogDict["CacheExtra"] as? NSDictionary ?? [:]
        let curProd = curExtra[MGKey.prodType] as? String ?? ""
        let ogProd = ogExtra[MGKey.prodType] as? String ?? currentOriginalMachineName()
        if !curProd.isEmpty && curProd != ogProd && curProd != currentOriginalMachineName() {
            return false
        }
        let knownTweakKeys: [String] = [
            MGKey.regionCode,
            MGKey.regionInfo,
            MGKey.regionSysconfig,
            MGKey.regModelNumber,
            MGKey.liquidGlassLowPower,
            MGKey.island,
            MGKey.AOTime,
            MGKey.AOD,
            MGKey.AODVibrancy,
            MGKey.chargeLim,
            MGKey.bootChime,
            MGKey.intInstall,
            MGKey.intBuild,
            MGKey.srd,
            MGKey.crashDet,
            MGKey.pwm,
            MGKey.appPencil,
            MGKey.camButton,
            MGKey.grapPefr,
            MGKey.actButton,
            MGKey.tapToWake,
            MGKey.stageMgr,
            MGKey.modelNameOuter1,
            MGKey.modelNameOuter2
        ] + MGKey.appIntellAllKeys + MGKey.advAppIntellKeys + MGKey.mediaHealthAllKeys + MGKey.experimentalCacheSlotKeys + MGKey.ipadosCacheEx
        for key in knownTweakKeys {
            if !mgPlistValuesEqual(curExtra[key], ogExtra[key]) {
                return false
            }
        }
        if let curArt = curExtra[MGKey.artwork] as? NSDictionary,
           let ogArt = ogExtra[MGKey.artwork] as? NSDictionary {
            if !mgPlistValuesEqual(curArt["ArtworkDeviceSubType"], ogArt["ArtworkDeviceSubType"]) ||
               !mgPlistValuesEqual(curArt["ArtworkDeviceProductDescription"], ogArt["ArtworkDeviceProductDescription"]) {
                return false
            }
        }
        if case .success((let layout, let curData)) = MGCacheDataCoordinator.shared.resolveValidated(for: currentDict),
           let origFlags = MGCacheDataCoordinator.shared.originalFlags(for: layout, savedOriginalDict: ogDict) {
            let curGT = curData[layout.greenTeaOffset] == 1
            let curNGT = curData[layout.notGreenTeaOffset] == 1
            if curGT != origFlags.greenTea || curNGT != origFlags.notGreenTea {
                return false
            }
            if let wOff = layout.wapiOffset, let origWapi = origFlags.wapi {
                if (curData[wOff] == 1) != origWapi {
                    return false
                }
            }
            for (fKey, fSlot) in layout.featureSlotIndices where layout.validateSingleBooleanSlot(fSlot, in: curData) {
                if let origVal = origFlags.extraSlots?[fKey], (curData[fSlot * 8] == 1) != origVal {
                    return false
                }
            }
        }
        return true
    }
    
    private func mgLoadData() -> NSMutableDictionary {
        do {
            let mgData = try Data(contentsOf: MGURL.fsGestaltURL)
            let preCheck = mgValidatePlistData(mgData)
            guard preCheck.0 else {
                throw preCheck.1
            }
            let vaultOutcome = try mgEnsureOriginalBackupWithVault(liveData: mgData)
            if vaultOutcome.recoveredFromVault {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    Alertinator.shared.alert(
                        title: L("已自动找回初始备份！"),
                        body: L("检测到应用曾卸载重装，已从系统安全金库无损恢复你最初未修改的 MobileGestalt 备份（SHA-256 校验通过）。")
                    )
                }
            } else if let dirtyWarn = vaultOutcome.suspectedDirtyWarning {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    Alertinator.shared.alert(
                        title: L("首次备份异常状态提示"),
                        body: L("\(dirtyWarn)\n\n当前系统状态已被保存为初始备份。若希望获取 100% 纯净基线，可在本页下方选择「清除并重建缓存」并重启。")
                    )
                }
            }
            
            guard let ogDict = NSDictionary(contentsOf: MGURL.savedGestaltURL),
                  let ogCacheExtra = ogDict["CacheExtra"] as? NSDictionary,
                  let ogArtwork = ogCacheExtra[MGKey.artwork] as? NSDictionary else {
                throw L("无法从 MobileGestalt 读取原始硬件配置")
            }
            
            mgOgSubtype = ogArtwork["ArtworkDeviceSubType"] as? Int ?? 0
            mgOgDeviceName = ogArtwork["ArtworkDeviceProductDescription"] as? String ?? ""
            
            guard let parsedBaseline = try PropertyListSerialization.propertyList(from: mgData, options: [], format: nil) as? NSDictionary,
                  let currentDict = try PropertyListSerialization.propertyList(from: mgData, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary else {
                throw L("无法解析 MobileGestalt 字典数据")
            }
            mgBaselineDict = parsedBaseline
            MGCacheDataCoordinator.shared.recordBaselineIfNeeded(liveDict: currentDict, savedOriginalDict: ogDict)
            switch MGCacheDataCoordinator.shared.resolveValidated(for: currentDict) {
            case .success((let layout, _)):
                let wapiDesc = layout.wapiOffset.map { String(format: "0x%X", $0) } ?? "N/A"
                print(String(format: "[*] (mg-cache) 本机动态解析成功：UUID=%@, 槽位=%d (%d字节), green-tea=0x%X, not-green-tea=0x%X, wapi=%@".loc,
                             layout.uuid, layout.slotCount, layout.byteCount, layout.greenTeaOffset, layout.notGreenTeaOffset, wapiDesc))
            case .failure(let err):
                print(L("[!] (mg-cache) 本机动态解析未通过，已锁定二进制缓存修改：\(err.localizedDescription)"))
            }
            
            if let cacheExtra = currentDict["CacheExtra"] as? NSDictionary,
               let artwork = cacheExtra[MGKey.artwork] as? NSDictionary {
                mgSubtype = artwork["ArtworkDeviceSubType"] as? Int ?? 0
                mgDeviceName = artwork["ArtworkDeviceProductDescription"] as? String ?? ""
                mgEnableDeviceName = (!mgDeviceName.isEmpty && mgDeviceName != mgOgDeviceName)
                mgProductType = cacheExtra[MGKey.prodType] as? String ?? currentOriginalMachineName()
                
                // Detect OS upgrade build mismatch between OriginalGestalt.plist and live MobileGestalt
                let ogBuild = ogDict["CacheVersion"] as? String ?? ""
                let curBuild = currentDict["CacheVersion"] as? String ?? ""
                if !hasPromptedBuildMismatch && !ogBuild.isEmpty && !curBuild.isEmpty && ogBuild != curBuild {
                    hasPromptedBuildMismatch = true
                    if isCurrentGestaltUnmodifiedComparedToOriginal(currentDict: currentDict, ogDict: ogDict) {
                        Alertinator.shared.alert(
                            title: L("检测到系统版本已更新"),
                            body: L("原始备份文件来自旧版系统 (\(ogBuild))，而当前系统已更新至 \(curBuild)（当前缓存处于未修改状态）。\n\n建议立即将原始备份同步更新为 \(curBuild) 的文件，以免后续误用旧版备份覆盖。"),
                            actionLabel: L("更新原始备份"),
                            action: {
                                try? mgSaveOriginalBackupWithDigest(mgData)
                                store.mgCurrentDict = mgLoadData()
                            }
                        )
                    } else {
                        print("(mg) notice: savedGestalt CacheVersion (\(ogBuild)) differs from current (\(curBuild))")
                    }
                }
            }
            
            return currentDict
        } catch {
            print("(mg) failed to get mobilegestalt: \(error.localizedDescription)")
            Haptic.shared.play(.heavy)
            Alertinator.shared.alert(title: L("读取 MobileGestalt 失败！"), body: L("当前无法正常加载配置文件，请检查日志。"), showCancel: false, actionLabel: L("返回"), action: { dismiss() })
        }
        
        return [:]
    }
    
    private func buildCandidateDict() throws -> NSMutableDictionary {
        let snapshotData = try PropertyListSerialization.data(fromPropertyList: store.mgCurrentDict, format: .binary, options: 0)
        guard let candidate = try PropertyListSerialization.propertyList(from: snapshotData, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary,
              let cacheExtra = candidate["CacheExtra"] as? NSMutableDictionary else {
            throw L("无法构建待写入的 CacheExtra 字典！")
        }
        guard let artwork = cacheExtra[MGKey.artwork] as? NSMutableDictionary else {
            throw L("检测到 ArtworkTraits (\(MGKey.artwork)) 字段缺失或非有效字典结构，为防止丢失屏幕特征已拦截写入！")
        }
        
        let targetSubtype = mgOverrideGates ? mgSubtype : mgOgSubtype
        if targetSubtype > 0 {
            artwork["ArtworkDeviceSubType"] = targetSubtype
        }
        let trimmedName = mgDeviceName.trimmingCharacters(in: .whitespacesAndNewlines)
        if mgEnableDeviceName {
            guard !trimmedName.isEmpty else {
                throw L("开启“自定义机型名称”时名称不能为空！")
            }
            artwork["ArtworkDeviceProductDescription"] = trimmedName
            cacheExtra[MGKey.modelNameOuter1] = trimmedName
            cacheExtra[MGKey.modelNameOuter2] = trimmedName
        } else {
            if !mgOgDeviceName.isEmpty {
                artwork["ArtworkDeviceProductDescription"] = mgOgDeviceName
            }
            for outerKey in [MGKey.modelNameOuter1, MGKey.modelNameOuter2] {
                if let ogVal = store.originalCacheExtraValue(forKey: outerKey) {
                    cacheExtra[outerKey] = ogVal
                } else {
                    cacheExtra.removeObject(forKey: outerKey)
                }
            }
        }
        
        let safeProdType = (!isAppleIntellHD() || mgOverrideGates) ? mgProductType : currentOriginalMachineName()
        if !safeProdType.isEmpty {
            cacheExtra[MGKey.prodType] = safeProdType
        }
        for item in customKeys {
            if let blockedReason = mgIsDangerousCacheExtraKey(item.key) {
                if item.isOn {
                    throw L("自定义键 \(item.key) 已被防白苹果护栏拦截：\(blockedReason)")
                }
                continue
            }
            if item.isOn {
                cacheExtra[item.key] = item.plistValue
            } else if let ogVal = store.originalCacheExtraValue(forKey: item.key) {
                cacheExtra[item.key] = ogVal
            } else {
                cacheExtra.removeObject(forKey: item.key)
            }
        }

        // Self-healing sanitizer: strip non-cached iOS 27 keys and binary CacheData slot keys from CacheExtra
        // in case the device was previously polluted by an older third-party tool before installing Gestalt.
        if raveSupported() {
            cacheExtra.removeObject(forKey: MGKey.regionInfo)
            cacheExtra.removeObject(forKey: "0L5PkT61qoH1b/B1USWqjQ")
        }
        for conflictKey in ["iyfxmLogGVIaH7aEgqwcIA", "4snMZS8LJkSctKypt2m+xA", "hiHut/WR+B9Lx/vd0WyeNg", "green-tea", "not-green-tea", "wapi"] + MGKey.advAppIntellKeys + MGKey.mediaHealthAllKeys + MGKey.experimentalCacheSlotKeys {
            cacheExtra.removeObject(forKey: conflictKey)
        }
        return candidate
    }
    
    private func prepareApplyPreview(isFromSheet: Bool = false) {
        do {
            let candidate = try buildCandidateDict()
            if case .failure(let cacheErr) = MGCacheDataCoordinator.shared.validateTransition(from: mgBaselineDict, to: candidate) {
                throw cacheErr.localizedDescription
            }
            let diffs = mgComputeDiff(from: mgBaselineDict, to: candidate)
            if diffs.isEmpty {
                Alertinator.shared.alert(title: L("没有待应用的更改"), body: L("当前各项配置与系统缓存文件中的内容完全一致，无需重复写入。"), showCancel: true)
                return
            }
            let payload = MGDiffPreviewPayload(diffs: diffs, candidate: candidate)
            if diffPreviewPayload != nil {
                diffPreviewPayload = nil
            }
            Alertinator.shared.runWhenPresentationIdle {
                diffPreviewPayload = payload
            }
        } catch {
            Alertinator.shared.alert(title: L("无法生成变更预览"), body: "\(error.localizedDescription)")
        }
    }

    private func promptGestaltFactoryRestore() {
        Alertinator.shared.alert(
            title: L("确认一键恢复本机参数？"),
            body: MGMsg.revertConfirm,
            actionLabel: L("确认恢复"),
            action: {
                switch mgExecuteFactoryRestore(alsoResetConfigAndKeypad: false) {
                case .restoredSuccessfully(let details):
                    Haptic.shared.play(.soft)
                    GestaltStore.shared.needsGestaltReload = true
                    Alertinator.shared.alert(
                        title: L("已恢复并校验参数！"),
                        body: details,
                        actionLabel: L("立即注销"),
                        action: { mgr.shouldRespring = true }
                    )
                case .blockedNeedsCleanRebuild(let title, let reason):
                    Alertinator.shared.alert(
                        title: title,
                        body: reason,
                        actionLabel: L("重建系统纯净缓存"),
                        action: {
                            switch mgExecuteCleanCacheRebuild(alsoResetConfigAndKeypad: false) {
                            case .success:
                                Alertinator.shared.alert(
                                    title: L("已准备缓存重建！"),
                                    body: MGMsg.mgResetComp,
                                    showCancel: false,
                                    actionLabel: L("退出并手动重启"),
                                    action: { exitinator() }
                                )
                            case .failure(let err):
                                Alertinator.shared.alert(title: L("重建缓存失败！"), body: err.localizedDescription)
                            }
                        }
                    )
                case .failed(let reason):
                    Alertinator.shared.alert(title: L("还原 MobileGestalt 失败！"), body: reason)
                }
            }
        )
    }

    private func mgCommit(_ mgDictToApply: NSMutableDictionary) {
        do {
            let cacheDataChanged = (mgBaselineDict["CacheData"] as? Data) != (mgDictToApply["CacheData"] as? Data)
            let data = try PropertyListSerialization.data(fromPropertyList: mgDictToApply, format: .binary, options: 0)
            let res = mgWriteDetailed(data)
            
            if res.0 {
                print("[*] successfully overwrote and verified mobilegestalt!")
                Haptic.shared.play(.soft)
                store.mgCurrentDict = mgLoadData()
                if autoRespring && !cacheDataChanged {
                    mgr.shouldRespring = true
                } else {
                    let needsRebootHint = store.isEnabled([MGKey.appIntell]) || store.hasRegionChanges
                    var extraHint = ""
                    if cacheDataChanged {
                        extraHint = L("\n\n⚠️ 本次修改了底层二进制缓存（国行底层限制 / Wi-Fi 显示 / 影像与健康硬件槽位），仅注销无法完全刷新系统守护进程，请务必【手动重启一次手机】使其生效！")
                    } else if needsRebootHint {
                        extraHint = L("\n\n若修改了地区限制或 Apple 智能，注销后建议手动重启一次设备以使 eligibilityd 完全刷新。")
                    }
                    Alertinator.shared.alert(
                        title: L("写入并读回校验成功！"),
                        body: AppMsg.applied + extraHint,
                        actionLabel: L("立即注销"),
                        action: { mgr.shouldRespring = true }
                    )
                }
            } else {
                throw res.1
            }
        } catch {
            print("(mg) failed to apply mobilegestalt: \(error.localizedDescription)")
            Alertinator.shared.alert(title: L("应用 MobileGestalt 失败！"), body: "\(error.localizedDescription)")
        }
    }
    
}

#Preview {
    GestaltView()
}
