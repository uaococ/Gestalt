//
//  MGInspectorView.swift
//  Gestalt
//
//  Read-only live MobileGestalt MGCopyAnswer verifier, dynamic CacheData slot inspector,
//  and Apple Intelligence 4-Factor readiness checkup panel.
//

import SwiftUI

// MARK: - Feature 2: Apple Intelligence 4-Factor Readiness Checkup Card

struct AppleIntelligenceCheckupCard: View {
    @ObservedObject var store: GestaltStore
    var hasWriteAccess: Bool = true

    private struct FactorItem: Identifiable {
        let id: String
        let title: String
        let detail: String
        let isReady: Bool
        let isLiveActive: Bool
    }

    private var expectedRegionModel: String {
        let hwProd = originalHardwareProductType()
        let ogReg = (store.originalCacheExtraValue(forKey: MGKey.regModelNumber) as? String) ?? ""
        if let m = regionalRegulatoryModelNumber(region: store.preferredTargetRegion, productType: hwProd, originalRegModel: ogReg) {
            return m
        }
        let staged = (store.cacheExtra[MGKey.regModelNumber] as? String) ?? ""
        if !staged.isEmpty { return staged }
        if !ogReg.isEmpty { return ogReg }
        return "A3473"
    }

    private var factors: [FactorItem] {
        // 1. RegionCode & RegionInfoFromSysconfig (target = selected region, generation-aware code)
        let targetCode = store.targetRegionCode
        let targetSuffix = store.targetRegionSuffix
        let stagedRegCode = (store.cacheExtra[MGKey.regionCode] as? String) ?? ""
        let stagedSysconfig = (store.cacheExtra[MGKey.regionSysconfig] as? String) ?? ""
        let ogRegCode = (store.originalCacheExtraValue(forKey: MGKey.regionCode) as? String) ?? stagedRegCode
        let isNativeNonRestrictedRegion = !ogRegCode.isEmpty && ogRegCode != "CH" && ogRegCode != "ZA"
        let isRegionCodeOnlyMode = (stagedRegCode == targetCode && stagedSysconfig != targetSuffix)
        let regionReady = (stagedRegCode == targetCode) || (isNativeNonRestrictedRegion && stagedRegCode != "CH")
        let liveRegion = mgQueryLiveString(forKey: MGKey.regionCode) ?? ""
        let regionLiveOK = !liveRegion.isEmpty && liveRegion != "CH" && liveRegion != "ZA"

        // 2. RegulatoryModelNumber (97JDvERpVwO+GHtthIh7hA) for the selected region, or Kept Factory Model in region-code-only mode
        let stagedRegModel = (store.cacheExtra[MGKey.regModelNumber] as? String) ?? ""
        let ogRegModel = (store.originalCacheExtraValue(forKey: MGKey.regModelNumber) as? String) ?? ""
        let targetModel = expectedRegionModel
        let regModelReady = isRegionCodeOnlyMode
            ? !stagedRegModel.isEmpty
            : ((!stagedRegModel.isEmpty && (stagedRegModel == targetModel || (stagedRegModel.hasPrefix("A") && stagedRegModel != ogRegModel))) || (isNativeNonRestrictedRegion && !stagedRegModel.isEmpty))
        let liveRegModel = mgQueryLiveString(forKey: MGKey.regModelNumber) ?? ""
        let regModelLiveOK = !liveRegModel.isEmpty && (liveRegModel == stagedRegModel || isNativeNonRestrictedRegion)

        // 3. China CacheData Gate (green-tea == 0) & InternalInstall / SiriHub / AdvAI Mutual Exclusion
        let intInstallConflict = store.isEnabled([MGKey.intInstall]) || store.isEnabled([MGKey.intBuild])
        let siriHubConflict = store.isSiriHubConflictActive()
        let advAIConflict = store.isAdvAppleIntellConflictActive()
        var greenTeaCleared = true
        if case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: store.mgCurrentDict) {
            greenTeaCleared = (data[layout.greenTeaOffset] == 0 && data[layout.notGreenTeaOffset] == 1)
        }
        let gateReady = !intInstallConflict && !siriHubConflict && !advAIConflict && greenTeaCleared
        let liveGreenTea = mgQueryLiveBool(forKey: MGCacheDataLayout.greenTeaKey) ?? false
        let liveIntInstall = mgQueryLiveBool(forKey: MGKey.intInstall) ?? false
        let liveSiriHub = mgQueryLiveBool(forKey: MGKey.siriHub) ?? false
        let liveAdvAIConflict = isLiveAdvAIConflictActive()
        let gateLiveOK = !liveGreenTea && !liveIntInstall && !liveSiriHub && !liveAdvAIConflict

        var gateDetail: String
        if intInstallConflict {
            gateDetail = L("⚠️ 检测到已开启 InternalInstall 内部模式（与 AI 互斥）")
        } else if siriHubConflict {
            gateDetail = L("⚠️ 检测到已开启 SiriHub 路由（会卡死“正在添加 Siri 支持内容”，可一键修复）")
        } else if store.isPersonalTranslatorAccidentallyDisabled() {
            gateDetail = L("⚠️ 检测到个人实时翻译槽位 (#266) 被旧版误关（会导致相册消除/扩图与相机 Siri 瞬间报错，可一键修复）")
        } else if advAIConflict {
            gateDetail = L("⚠️ 检测到已开启进阶 AI 实验槽位（会导致照片“高质量”消除报错，可一键修复）")
        } else if !greenTeaCleared {
            gateDetail = L("国行 green-tea 限制槽位未解除（建议开启下方底层解除）")
        } else {
            gateDetail = L("green-tea=false · 无内部调试、SiriHub 与消除冲突")
        }

        // 4. Hardware AI Eligibility & Sub-capabilities
        let nativeAI = isAppleIntellHD()
        let nativeAdvAI = isAdvAppleIntellHD()
        let stagedAI = nativeAI || store.mgKeyBinding(MGKey.appIntellAllKeys).wrappedValue
        let aiReady = stagedAI
        let liveAI = mgQueryLiveBool(forKey: MGKey.appIntell) ?? nativeAI

        let hwProd = originalHardwareProductType()
        let aiDetail: String
        if nativeAdvAI {
            aiDetail = L("本机 (\(hwProd)) 原生支持全部 AI 与 iOS 27 进阶能力")
        } else if nativeAI {
            aiDetail = L("本机 (\(hwProd)) 硬件原生支持 Apple 智能（含照片消除、通话录音与转写）")
        } else {
            aiDetail = stagedAI
                ? L("已开启旧机型 AI 总开关与消除/手写子能力（需配合机型伪装）")
                : L("旧机型未开启 AI 开关（需开启并配合机型伪装）")
        }

        let regCodeDisplay = stagedRegCode.isEmpty ? L("未设置") : stagedRegCode
        let sysconfigDisplay = stagedSysconfig.isEmpty ? L("未设置") : stagedSysconfig
        let liveRegionDisplay = liveRegion.isEmpty ? L("未知") : liveRegion
        let keptRegModelDisplay = stagedRegModel.isEmpty ? L("默认") : stagedRegModel
        let stagedRegModelDisplay = stagedRegModel.isEmpty ? L("未设置") : stagedRegModel
        let liveRegModelDisplay = liveRegModel.isEmpty ? L("未知") : liveRegModel

        return [
            FactorItem(
                id: "region",
                title: isRegionCodeOnlyMode ? L("1. 区域代码标识 (仅 \(targetCode) 兼容模式)") : L("1. 销售地区标识 (\(targetCode) / \(targetSuffix))"),
                detail: L("配置：\(regCodeDisplay) / \(sysconfigDisplay) · 真机实时：\(liveRegionDisplay)"),
                isReady: regionReady,
                isLiveActive: regionLiveOK
            ),
            FactorItem(
                id: "regmodel",
                title: isRegionCodeOnlyMode ? L("2. 监管型号（保留原厂 \(keptRegModelDisplay)）") : L("2. 监管型号 (\(targetModel))"),
                detail: L("配置：\(stagedRegModelDisplay) · 真机实时：\(liveRegModelDisplay)"),
                isReady: regModelReady,
                isLiveActive: regModelLiveOK
            ),
            FactorItem(
                id: "gate",
                title: L("3. 国行门控与互斥锁检查"),
                detail: gateDetail,
                isReady: gateReady,
                isLiveActive: gateLiveOK
            ),
            FactorItem(
                id: "ai",
                title: L("4. 端侧 AI 准入与子能力"),
                detail: aiDetail,
                isReady: aiReady,
                isLiveActive: liveAI
            )
        ]
    }

    var body: some View {
        let items = factors
        let readyCount = items.filter(\.isReady).count
        let allReady = (readyCount == items.count)
        let allLive = items.allSatisfy(\.isLiveActive)

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: allReady ? "sparkles" : "wand.and.stars")
                    .foregroundStyle(allReady ? Color.green : Color.orange)
                    .font(.subheadline.weight(.semibold))
                Text("Apple 智能激活四要素体检")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(allLive ? L("真机已生效") : (allReady ? L("已配齐 · 待应用重启") : L("已配齐 \(readyCount)/\(items.count)")))
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(allLive ? Color.green.opacity(0.18) : (allReady ? Color.blue.opacity(0.18) : Color.orange.opacity(0.18)))
                    )
                    .foregroundStyle(allLive ? Color.green : (allReady ? Color.blue : Color.orange))
            }

            VStack(alignment: .leading, spacing: 7) {
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: item.isReady ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundStyle(item.isReady ? Color.green : Color.orange)
                            .font(.caption)
                            .padding(.top, 2)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.primary)
                            Text(item.detail)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }

            HStack(spacing: 10) {
                if !allReady {
                    Button {
                        Haptic.shared.play(.soft)
                        store.applyAppleIntelligenceOneClickFix()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "bolt.fill")
                            Text("一键配齐 / 修复")
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.accentColor, in: Capsule())
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .disabled(!hasWriteAccess && !weOnADebugBuild)
                }

            }
            .padding(.top, 2)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Feature 1: Read-Only Live MGCopyAnswer Verifier & Dynamic Slot Inspector

struct MGInspectorView: View {
    @ObservedObject var store: GestaltStore

    private struct CuratedProbeItem: Identifiable {
        var id: String { key }
        let title: String
        let key: String
        let category: String
    }

    private var curatedItems: [CuratedProbeItem] {
        [
            // Region & Regulatory
            CuratedProbeItem(title: L("销售地区代码 (RegionCode)"), key: MGKey.regionCode, category: L("国行解锁与地区准入")),
            CuratedProbeItem(title: L("系统销售地区 (RegionInfoFromSysconfig)"), key: MGKey.regionSysconfig, category: L("国行解锁与地区准入")),
            CuratedProbeItem(title: L("监管型号 (RegulatoryModelNumber)"), key: MGKey.regModelNumber, category: L("国行解锁与地区准入")),
            CuratedProbeItem(title: L("非国行设备标记 (not-green-tea)"), key: MGCacheDataLayout.notGreenTeaKey, category: L("国行解锁与地区准入")),
            CuratedProbeItem(title: L("国行限制标记 (green-tea)"), key: MGCacheDataLayout.greenTeaKey, category: L("国行解锁与地区准入")),
            CuratedProbeItem(title: L("无线局域网显示标记 (wapi)"), key: MGCacheDataLayout.wapiKey, category: L("国行解锁与地区准入")),
            // Apple Intelligence & iOS 27 AI
            CuratedProbeItem(title: L("Apple智能 (GenerativeModelSystems)"), key: MGKey.appIntell, category: L("Apple 智能与 iOS 27 AI")),
            CuratedProbeItem(title: L("相册“消除”功能 (Photos Clean Up)"), key: MGKey.photosCleanUp, category: L("Apple 智能与 iOS 27 AI")),
            CuratedProbeItem(title: L("个人实时翻译 (Personal Translator)"), key: MGKey.personalTranslator, category: L("Apple 智能与 iOS 27 AI")),
            // [测试特性] Experimental Slots
            CuratedProbeItem(title: L("[测试] 地区相机快门音豁免"), key: MGKey.shutterRelaxation, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 高低功耗双麦并发拾音"), key: MGKey.concurrentHPLPMics, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 相册局部光影重绘"), key: MGKey.photosLocalLight, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 超取景框空间捕获"), key: MGKey.spatialOverCapture, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 立体声视频拾音"), key: MGKey.stereoAudioRec, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 旧机型显示电池循环与日期"), key: MGKey.legacyBatteryInfo, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 户外高亮全天候显示"), key: MGKey.highLuminanceAOD, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] CarPlay Ultra 多屏车载"), key: MGKey.carPlay2, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 120Hz 触控采样投递"), key: MGKey.touchDelivery120Hz, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 临床助听器音频均衡"), key: MGKey.hearingAidEQ, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 睡眠呼吸暂停风险检测"), key: MGKey.breathingDisturbances, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 美版血氧软件限制开关"), key: MGKey.usBloodOxygen, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 户外极限运动模式"), key: MGKey.workoutUltra, category: L("测试特性 (CacheData 实验项)")),
            CuratedProbeItem(title: L("[测试] 端侧 Siri Hub 意图路由"), key: MGKey.siriHub, category: L("测试特性 (CacheData 实验项)"))
        ]
    }

    var body: some View {
        curatedVerificationSections
    }

    // MARK: - Tab 0: Curated Live Verification

    @ViewBuilder
    private var curatedVerificationSections: some View {
        let layoutResult = MGCacheDataCoordinator.shared.resolveValidated(for: store.mgCurrentDict)
        let ogDict = NSDictionary(contentsOf: MGURL.savedGestaltURL)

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

        let categories = [L("国行解锁与地区准入"), L("Apple 智能与 iOS 27 AI")]
        Section {
            ForEach(categories, id: \.self) { cat in
                ForEach(curatedItems.filter { $0.category == cat }) { item in
                    curatedRow(for: item, layoutResult: layoutResult, ogDict: ogDict)
                }
            }
        }
    }

    private func titleParts(_ title: String) -> (String, String?) {
        guard let idx = title.firstIndex(of: "(") else { return (title, nil) }
        let base = String(title[..<idx]).trimmingCharacters(in: .whitespaces)
        return (base, String(title[idx...]))
    }

    @ViewBuilder
    private func curatedRow(
        for item: CuratedProbeItem,
        layoutResult: Result<(MGCacheDataLayout, Data), MGCacheResolutionError>,
        ogDict: NSDictionary?
    ) -> some View {
        let info = evaluateKeyState(key: item.key, layoutResult: layoutResult, ogDict: ogDict)
        let (titleBase, titleParen) = titleParts(item.title)
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(titleBase)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let titleParen {
                    Text(titleParen)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text(info.badgeText)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(info.badgeColor.opacity(0.16)))
                    .foregroundStyle(info.badgeColor)
            }


            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("原机备份")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(info.originalText)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Divider().frame(height: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text("当前配置")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(info.stagedText)
                        .font(.system(.caption, design: .monospaced).weight(.medium))
                        .foregroundStyle(.primary)
                }
                Divider().frame(height: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text("MGCopyAnswer 真机值")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(info.liveText)
                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                        .foregroundStyle(info.badgeColor)
                }
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 3)
    }

    private struct KeyEvaluation {
        let originalText: String
        let stagedText: String
        let liveText: String
        let badgeText: String
        let badgeColor: Color
    }

    private func evaluateKeyState(
        key: String,
        layoutResult: Result<(MGCacheDataLayout, Data), MGCacheResolutionError>,
        ogDict: NSDictionary?
    ) -> KeyEvaluation {
        let liveText = mgQueryLiveFormatted(forKey: key)
        let ogExtra = ogDict?["CacheExtra"] as? NSDictionary
        let ogData = ogDict?["CacheData"] as? Data

        var origValText = L("未设置")
        var stagedValText = L("未设置")
        var hasStagedValue = false

        if case .success((let layout, let curData)) = layoutResult,
           let slotIdx = layout.slotIndex(forKey: key),
           layout.validateSingleBooleanSlot(slotIdx, in: curData) {
            let off = slotIdx * 8
            let curBit = curData[off] == 1
            stagedValText = curBit ? "true (0x01)" : "false (0x00)"
            hasStagedValue = true

            if let ogData, ogData.count == layout.byteCount, layout.validateSingleBooleanSlot(slotIdx, in: ogData) {
                let ogBit = ogData[off] == 1
                origValText = ogBit ? "true (0x01)" : "false (0x00)"
            } else if let recorded = MGCacheDataCoordinator.shared.originalSlotValue(forKey: key, layout: layout, savedOriginalDict: ogDict) {
                origValText = recorded ? "true (0x01)" : "false (0x00)"
            }
        } else {
            // CacheExtra 字典键不显示字典键行（哈希与“字典键”标记均隐藏）
            if let ogVal = ogExtra?[key] {
                origValText = mgFormatValue(ogVal)
            }
            if let curVal = store.cacheExtra[key] {
                stagedValText = mgFormatValue(curVal)
                hasStagedValue = true
            }
        }

        let liveNorm = normalizeComparison(liveText)
        let stagedNorm = normalizeComparison(stagedValText)
        let origNorm = normalizeComparison(origValText)

        let badgeText: String
        let badgeColor: Color
        if stagedNorm != origNorm && hasStagedValue {
            if liveNorm == stagedNorm {
                badgeText = L("已修改并真机生效")
                badgeColor = .green
            } else {
                badgeText = L("⏳ 待应用生效")
                badgeColor = .orange
            }
        } else if liveNorm == "true" {
            badgeText = L("本机原生")
            badgeColor = .blue
        } else {
            badgeText = L("原厂默认")
            badgeColor = .secondary
        }

        return KeyEvaluation(
            originalText: origValText,
            stagedText: stagedValText,
            liveText: liveText,
            badgeText: badgeText,
            badgeColor: badgeColor
        )
    }

    private func normalizeComparison(_ text: String) -> String {
        if text.hasPrefix("true") || text == "1 (Int)" || text == "1" { return "true" }
        if text.hasPrefix("false") || text == "0 (Int)" || text == "0" || text.hasPrefix("nil") { return "false" }
        return text
    }
}
