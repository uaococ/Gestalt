//
//  GestaltStore.swift
//  Gestalt
//
//  Created by lunginspector on 8/19/26.
//

import SwiftUI

import Combine

enum MGURL {
    static let fsGestaltURL = URL(fileURLWithPath: "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist")
    static let savedGestaltURL = URL.documentsDirectory.appendingPathComponent("OriginalGestalt.plist")
    static let savedGestaltSHA256URL = URL.documentsDirectory.appendingPathComponent("OriginalGestalt.sha256")
    // System-level vault inside mobilegestaltcache Caches: survives sideload app uninstall/reinstall while excluded from iCloud/Finder migration
    static let systemVaultGestaltURL = URL(fileURLWithPath: "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/.gestalt_factory_vault.plist")
    static let systemVaultSHA256URL = URL(fileURLWithPath: "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/.gestalt_factory_vault.sha256")
}

enum MGRegionUnlockMode: String, CaseIterable, Identifiable {
    case fullUS = "full_us"
    case regionCodeOnly = "ll_only"

    static let defaultsKey = "mgRegionUnlockMode"
    var id: String { rawValue }
}

enum MGMsg {
    // warnings
    static func regionUnlockPrompt(region: MGTargetRegion, productType: String) -> String {
        let code = region.regionCode(forProductType: productType)
        let suffix = region.regionSuffix(forProductType: productType)
        return L("开启后默认把销售地区改为完整\(region.displayName) (\(code) + \(suffix)) 并映射对应\(region.displayName)监管型号 (Axxxx)；你也可在下方子选项切换为「仅改地区代码 \(code)（保留 CH/A 后缀与双卡兼容）」。请遵守当地法律法规并自行承担使用风险。")
    }
    /// 地区修改模式说明：固定文本（以美国为例），不随所选目标地区变化
    static var regionModeInfo: String {
        L("1. 完整修改 LL + LL/A（默认）：\n同时将地区代码改为LL、销售地区改为LL/A，并自动填入对应美国监管型号，跨地区受限特性（海外版 Apple 智能、快门静音、健康地区特性等）一致性最完整。\n\n2. 仅改地区代码 LL（保留 CH/A 后缀与双卡兼容）：\n仅将地区代码改为 LL，保留原机销售地区与监管型号。既可满足基础 Apple 智能准入，让「设置->关于本机」型号末尾继续显示 CH/A，也能避免国行双实体卡槽 + eSIM 机型（18 Pro/ ProMax）因映射无卡槽目标地区型号引发基带卡槽冲突。")
    }
    static var ipadOS: String { L("如果你当前设置了字母数字混合锁屏密码，请切勿开启此项！开启后也切勿关闭“在台前调度中显示程序坞”，否则会导致设备软砖（白苹果循环）。启用 iPadOS 界面后可能出现界面错位、部分应用不兼容等问题。") }
    static var support: String { L("请提前备份重要数据！如果某项修改未按预期生效，请勿向官方仓库提交支持请求。许多功能同时受限于设备硬件与 Apple 服务器策略，所有修改均需自行承担风险。") }
    static var mgReset: String { L("重置 MobileGestalt 将删除系统原始缓存文件并让系统在重启时重新生成。这有助于彻底清除无法还原的修改，但存在极低概率引发异常，请谨慎操作。") }
    
    // info
    static var chinaCacheUnlock: String { L("通过从本机内存加载的系统库 (libMobileGestalt.dylib) 实时动态解析二进制 CacheData 槽位偏移，将国行底层限制标记 green-tea 设为 false、not-green-tea 设为 true。\n\n• 可在所有国行设备上解锁 FaceTime 音频（语音通话）与 AI 底层地区准入；\n• 在自带物理 eSIM 芯片的国行机型（如 iPhone Air、iPhone 18 系列等内置 eUICC 芯片机型）上，可解除系统层针对境外 eSIM 的地理围栏拦截（注：常规纯双实体卡槽国行主板物理空焊 eUICC 芯片，无法通过纯软件写入虚拟卡）。\n\n⚠️ 注意：在 iOS 26/27 中，国行特有的单应用三态联网菜单（“关闭 / 无线局域网 / 无线局域网与蜂窝数据”）同样受 green-tea 标记控制。即使保持下方“无线局域网改 Wi-Fi”关闭，开启本项解除国行底层限制后，系统网络权限也会切换为国际版“蜂窝数据”独立开关模式（关闭本项并重启即可随时原样恢复）。\n\n安全策略：仅当本机 CacheUUID、总长度、有效位及填充字节 100% 匹配通过时才允许修改；应用后请手动重启手机生效。") }
    static var wapiToWifi: String { L("通过本机系统库实时动态解析 wapi 布尔槽位偏移并设为 false，将系统“设置”与控制中心里的“无线局域网”统一显示为国际版的“Wi-Fi”。\n\n⚠️ 重要提示：开启后将会【丢失国行特有的“不允许联网”功能】（即“使用无线局域网与蜂窝网络的 App”中的“关闭”选项）！国际版逻辑仅允许单独关闭“蜂窝数据”，无法禁止单个应用使用 Wi-Fi 联网（如第三方输入法或离线应用将无法彻底断网），同时“启用 WAPI”开关也会隐藏。\n\n如需保留应用“不允许联网”权限控制，请保持此项关闭；若已开启，关闭此开关重新应用并手动重启手机即可原样恢复。") }
    static var advAppleIntell: String { L("【防呆护栏警告】真机（iPhone 15 Pro Max · iPhone16,2 与 iPhone 18 Pro Max · iPhone19,7）底层探针交叉核验确认：iOS 27 音频智能 (rb2tKZxlj0Gm2tBmUQSLqQ，槽位 #178) 在 iPhone / iPad 设备树中默认均为 false（0x00），而个人实时翻译 (M1n2sAqf33NAOgZRGxQYBA，槽位 #266) 在所有原生支持 Apple 智能的 iPhone（iPhone 15 Pro 及以上机型）上已自动开启为 true（0x01）。\n\n⚠️ 在 iPhone / iPad 上强行开启非原生的 Audio Intelligence (#178)，或误将原生 AI 机型的 Personal Translator (#266) 设为 false，均会导致系统 GenerativeModels / ModelCatalog 管线校验瞬间断路——直接造成照片【高质量消除、扩图、重构】与【相机 Siri】0 秒瞬间报错！\n\n常规通话录音、语音备忘录转写与系统翻译均由主 AI 开关完整支持。安全护栏已自动校准本机基线（原生 AI 机型锁定 #266=true、#178=false）；若此前受旧版本影响出现槽位偏差，关闭此开关并应用冷重启即可彻底恢复。") }
    static var expSiriHubInfo: String { L("【防呆护栏警告】真机实测表明：DeviceSupportsSiriHub (waGD2UTpntjbDXD1r3oALQ) 属于带屏家居中枢硬件 (HomeAccessory / HomePad) 专属路由标记。\n\n⚠️ 在 iPhone / iPad 上开启会导致 assistantd 请求不存在的 SiriHub 模型资产，使 Apple 智能无限卡死在“正在添加 Siri 支持内容，更新完成前，Siri 将无法使用”！\n\n安全护栏已默认锁定禁止在 iPhone / iPad 上新开启此项；如果你在旧版本曾开启过此开关，可直接关闭此项并手动重启手机即可恢复正常。") }
    static var spoofAI: String { L("对于不支持 Apple 智能的旧机型，仅开启开关无法下载端侧 AI 模型，还需伪装为支持的机型；但伪装机型可能导致面容 ID 失效。取消机型伪装后，请勿再次进入“设置 -> Apple 智能与 Siri”页面。") }
    static var mgResetComp: String { L("已移除当前 MobileGestalt 缓存并将旧备份安全归档。请立即【手动重启你的设备】，系统将在开机时从硬件熔丝重新生成 100% 纯净的参数。") }
    static var revertComp: String { L("已通过 SHA-256 与物理落盘校验恢复本机备份，并已同步清空本地自定义开关残留。建议【手动重启一次手机】以确保所有底层参数彻底复原。") }
    static var revertConfirm: String { L("即将执行本机参数恢复：\n\n1. 严格核对备份的 SHA-256 摘要、系统版本、CacheUUID 与真实硬件型号；\n2. 通过无零字节窗口原位刷盘 (pwrite + F_FULLFSYNC) 恢复 MobileGestalt 并读回验证；\n3. 同步复位本地自定义键值、自定义机型名与越界门禁开关，杜绝残留回写。") }

    // settings
    static var mgResetSavWarn: String { L("重新生成原始备份前，请确保当前已还原所有修改，否则当前处于开启状态的修改会被写入新的原始备份中！") }
}

enum MGKey {
    // bindings
    static let ipadosCacheEx = [
        "uKc7FPnEO++lVhHWHFlGbQ", // ipad
        "mG0AnH/Vy1veoqoLRAIgTA", // MedusaFloatingLiveAppCapability
        "UCG5MkVahJxG1YULbbd5Bg", // MedusaOverlayAppCapability
        "ZYqko/XM5zD3XBfN5RmaXA", // MedusaPinnedAppCapability
        "nVh/gwNpy7Jv1NOk00CMrw", // MedusaPIPCapability,
        "qeaj75wk3HF4DwQ8qbIi7g", // DeviceSupportsEnhancedMultitasking
    ]
    
    // hardware features
    static let island = "YlEtTtHlNesRBMal1CqRaA" // DeviceSupportsDynamicIsland
    static let AOTime = "j8/Omm6s1lsmTDFsXjsBfA" // DeviceSupportsAlwaysOnTime
    static let AOD = "2OOJf1VhaM7NxfRok3HbWQ" // DeviceSupportsAlwaysOnDisplay
    static let AODVibrancy = "ykpu7qyhqFweVMKtxNylWA" // DeviceSupportsAODVibrancy
    static let liquidGlassLowPower = "SAGvsp6O6kAQ4fEfDJpC4Q" // Liquid Glass Low-Power Rendering
    static let chargeLim = "37NVydb//GP/GrhuTN+exg" // DeviceSupports80ChargeLimit
    static let bootChime = "QHxt+hGLaBPbQJbXiUJX3w" // DeviceSupportsBootChime
    
    // internal
    static let intInstall = "EqrsVvjcYDdxHBiQmGhAWw" // apple-internal-install
    static let intBuild = "LBJfwOEzExRxzlAnSuI7eg" // InternalBuild
    
    // eligibility
    static let srd = "XYlJKKkj2hztRP1NWWnhlw" // ResearchFuse
    static let appIntell = "A62OafQ85EJAiiqKn4agtg" // DeviceSupportsGenerativeModelSystems
    static let appIntellAllKeys = [
        "A62OafQ85EJAiiqKn4agtg", // DeviceSupportsGenerativeModelSystems
        "XNCjqOupLM/S8fNyxRNQTA", // Photos Clean Up
        "YgYIIViDt1kgzyIsIV61vA", // Handwriting Synthesis
    ]
    static let audioIntell = "rb2tKZxlj0Gm2tBmUQSLqQ" // supports-audio-intelligence
    static let personalTranslator = "M1n2sAqf33NAOgZRGxQYBA" // supports-personal-translator
    static let advAppIntellKeys = [
        "rb2tKZxlj0Gm2tBmUQSLqQ", // Audio Intelligence
        "M1n2sAqf33NAOgZRGxQYBA", // Personal Translator
    ]
    static let advAppIntellRules: [MGSlotRule] = [
        MGSlotRule(key: "rb2tKZxlj0Gm2tBmUQSLqQ", targetValue: true, required: false),
        MGSlotRule(key: "M1n2sAqf33NAOgZRGxQYBA", targetValue: true, required: false),
    ]
    static let regionCode = "h63QSdBCiT/z0WU6rdQv6Q" // RegionCode
    static let regionInfo = "zHeENZu+wbg7PUprwNwBWg" // RegionInfo
    static let regionSysconfig = "yK+xavymRGZ3xWc1tb8XDg" // RegionInfoFromSysconfig
    static let regModelNumber = "97JDvERpVwO+GHtthIh7hA" // RegulatoryModelNumber

    // media, camera & health (CacheData boolean slots)
    static let spatialAudioRec = "X6NGcYcvHmbqlR8hLXASJA"     // spatial-audio-recording
    static let mediaHealthAllKeys = [
        "aVL5GE3tx0LSCI/ErfrJGA",
        "X6NGcYcvHmbqlR8hLXASJA",
        "/EVOCjM/Nmb2roP5ebtEFA",
        "gQDt76Te0SPw7N8oTLrBFw",
        "4fh9efw4o1yaFqkXNCXoeA",
    ]
    
    // prefs
    static let crashDet = "HCzWusHQwZDea6nNhaKndw" // DeviceSupportsCollisionSOS
    static let pwm = "6IejgN+1Fmu5/QrZFOIeNw" // DeviceSupportsPulseWidthMaximization
    static let appPencil = "yhHcB0iH0d1XzPO/CFd3ow" // DeviceSupportsApplePencil
    static let camButton = "CwvKxM2cEogD3p+HYgaW0Q" // CameraButtonCapability
    static let grapPefr = "oOV1jhJbdV3AddkcCg0AEA" // apple-graphics-performance-tier
    static let actButton = "cT44WE1EohiwRzhsZ8xEsw" // RingerButtonCapability
    static let tapToWake = "yZf3GTRMGTuwSV/lD7Cagw" // DeviceSupportsTapToWake
    
    // ipados
    static let stageMgr = "qeaj75wk3HF4DwQ8qbIi7g" // DeviceSupportsEnhancedMultitasking
    
    // lookup
    static let artwork = "oPeik/9e8lQWMszEjbPzng" // ArtworkTraits
    static let prodType = "h9jDsbgj7xIVeIQ8S3/X3Q" // ProductType
    static let modelNameOuter1 = "Z/dqyWS6OZTRy10UcmUAhw" // DeviceProductDescription
    static let modelNameOuter2 = "bbtR9jQx50Fv5Af/affNtA" // MarketingNameString

    // [测试特性] Experimental CacheData Boolean Slot Keys
    static let shutterRelaxation = "P4ZJVy/zYuLy4ejRKP+0DA"
    static let concurrentHPLPMics = "dI30ovtFUIeLioNQKDMbGQ"
    static let photosLocalLight = "m9ORTKMgu9A+zF+A61Zz5A"
    static let spatialOverCapture = "SjQQ07G8UacM7E69G7dPbg"
    static let stereoAudioRec = "YlK+0xmxNWhNn/+r8SM8kA"
    static let legacyBatteryInfo = "Rq0MF/w+gXM66Ii4fkWOzg"
    static let highLuminanceAOD = "7brdL5xrEUWnlF9C0kdg5A"
    static let carPlay2 = "PR+xeEtTAiUN0R25+EYGfw"
    static let touchDelivery120Hz = "2OK50OGmkXM1ospsh766WQ"
    static let hearingAidEQ = "SMgTCc2v9AU2ziIHRX8qww"
    static let breathingDisturbances = "e0HV2blYUDBk/MsMEQACNA"
    static let usBloodOxygen = "E4vGMChwcVRKD8hMVxnRvg"
    static let workoutUltra = "fu+4kyf8VcMBtgbMyJlLtg"
    static let siriHub = "waGD2UTpntjbDXD1r3oALQ"

    static let experimentalCacheSlotKeys: [String] = [
        shutterRelaxation,
        concurrentHPLPMics,
        photosLocalLight,
        spatialOverCapture,
        stereoAudioRec,
        legacyBatteryInfo,
        highLuminanceAOD,
        carPlay2,
        touchDelivery120Hz,
        hearingAidEQ,
        breathingDisturbances,
        usBloodOxygen,
        workoutUltra,
        siriHub,
    ]
}

struct MGSlotRule: Equatable {
    let key: String
    let targetValue: Bool
    var required: Bool = true
}

final class GestaltStore: ObservableObject {
    static let shared = GestaltStore()
    
    @Published var mgCurrentDict = NSMutableDictionary()
    var cacheExtra: NSMutableDictionary {
        return mgCurrentDict["CacheExtra"] as? NSMutableDictionary ?? NSMutableDictionary()
    }

    /// Set by the Settings tab after a backup import / regenerate / restore so
    /// the Gestalt page reloads its staged dict the next time it appears.
    @Published var needsGestaltReload = false

    init() {}

    /// Load the live MobileGestalt dict from disk if the store is still empty,
    /// so tabs that never visited the Gestalt page (e.g. Home's live verifier)
    /// can show staged values. Best effort and silent: the Gestalt page's own
    /// loader re-reads with full vault handling and alerts on its first visit.
    func ensureLiveDictLoaded() {
        guard mgCurrentDict.count == 0 else { return }
        guard let data = try? Data(contentsOf: MGURL.fsGestaltURL),
              mgValidatePlistData(data).0,
              let dict = try? PropertyListSerialization.propertyList(from: data, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary else { return }
        if let vaultOutcome = try? mgEnsureOriginalBackupWithVault(liveData: data) {
            _ = vaultOutcome
        }
        if let ogDict = NSDictionary(contentsOf: MGURL.savedGestaltURL) {
            MGCacheDataCoordinator.shared.recordBaselineIfNeeded(liveDict: dict, savedOriginalDict: ogDict)
        }
        mgCurrentDict = dict
    }
    
    // MARK: helpers
    func originalCacheExtraValue(forKey key: String) -> Any? {
        guard let ogDict = NSDictionary(contentsOf: MGURL.savedGestaltURL),
              let ogCacheExtra = ogDict["CacheExtra"] as? NSDictionary else {
            return nil
        }
        return ogCacheExtra[key]
    }
    
    func restoreOrRemoveKey(_ key: String) {
        if let ogVal = originalCacheExtraValue(forKey: key) {
            self.cacheExtra[key] = ogVal
        } else {
            self.cacheExtra.removeObject(forKey: key)
        }
    }

    func disableBooleanExtraKey(_ key: String, enableValue: Int = 1) {
        if let ogVal = originalCacheExtraValue(forKey: key) {
            // If OriginalGestalt.plist was captured on an already-polluted system (e.g. another tool injected `1`),
            // strip the polluted key instead of restoring `1` so the user can turn the switch off directly.
            if let ogNum = ogVal as? NSNumber, ogNum.intValue == enableValue {
                self.cacheExtra.removeObject(forKey: key)
            } else {
                self.cacheExtra[key] = ogVal
            }
        } else {
            self.cacheExtra.removeObject(forKey: key)
        }
    }
    
    // MARK: actions
    
    func isKeyEnabled(_ key: String, enableValue: Int = 1) -> Bool {
        if let num = self.cacheExtra[key] as? NSNumber, num.intValue == enableValue {
            return true
        }
        if case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict),
           let slotIdx = layout.slotIndex(forKey: key),
           layout.validateSingleBooleanSlot(slotIdx, in: data),
           data[slotIdx * 8] == 1 {
            let savedOrig = NSDictionary(contentsOf: MGURL.savedGestaltURL)
            let origVal = MGCacheDataCoordinator.shared.originalSlotValue(forKey: key, layout: layout, savedOriginalDict: savedOrig) ?? false
            if !origVal {
                return true
            }
        }
        return false
    }

    func isEnabled(_ keys: [String], enableValue: Int = 1) -> Bool {
        guard !keys.isEmpty else { return false }
        return keys.allSatisfy { self.isKeyEnabled($0, enableValue: enableValue) }
    }
    
    func strVal(forKey key: String) -> String {
        let value = self.cacheExtra[key] as? String ?? ""
        return value
    }
    
    // MARK: bindings
    func mgKeyBinding(_ keys: [String], defaultValue: Int = 0, enableValue: Int = 1) -> Binding<Bool> {
        return Binding(get: {
            guard !keys.isEmpty else {
                return false
            }
            return keys.allSatisfy { self.isKeyEnabled($0, enableValue: enableValue) }
        }, set: { enabled in
            self.objectWillChange.send()
            for key in keys {
                if enabled {
                    self.cacheExtra[key] = enableValue
                } else {
                    self.disableBooleanExtraKey(key, enableValue: enableValue)
                }
            }
            // Dual-write CacheData slot if this key also has a valid boolean slot in CacheData
            // (bypasses libMobileGestalt's _MGCacheSetValueForKey tbnz validity short-circuit)
            if case .success((let layout, var data)) = MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict) {
                let savedOrig = NSDictionary(contentsOf: MGURL.savedGestaltURL)
                var touchedSlot = false
                for key in keys {
                    if let slotIdx = layout.featureSlotIndices[key],
                       layout.validateSingleBooleanSlot(slotIdx, in: data) {
                        if enabled {
                            data[slotIdx * 8] = (enableValue != 0) ? 1 : 0
                        } else {
                            let origVal = MGCacheDataCoordinator.shared.originalSlotValue(forKey: key, layout: layout, savedOriginalDict: savedOrig) ?? false
                            data[slotIdx * 8] = origVal ? 1 : 0
                        }
                        touchedSlot = true
                    }
                }
                if touchedSlot {
                    let testDict = NSMutableDictionary(dictionary: self.mgCurrentDict)
                    testDict["CacheData"] = data
                    if case .success = layout.validatePlist(testDict) {
                        self.mgCurrentDict["CacheData"] = data
                    }
                }
            }
        })
    }
    
    var preferredRegionUnlockMode: MGRegionUnlockMode {
        get {
            let raw = UserDefaults.standard.string(forKey: MGRegionUnlockMode.defaultsKey) ?? MGRegionUnlockMode.fullUS.rawValue
            return MGRegionUnlockMode(rawValue: raw) ?? .fullUS
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: MGRegionUnlockMode.defaultsKey)
        }
    }

    // 目标地区（更改地区要改成的地区，默认美国；与 MGRegionUnlockMode 分开保存）
    var preferredTargetRegion: MGTargetRegion {
        get {
            let raw = UserDefaults.standard.string(forKey: MGTargetRegion.defaultsKey) ?? MGTargetRegion.us.rawValue
            return MGTargetRegion(rawValue: raw) ?? .us
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: MGTargetRegion.defaultsKey)
        }
    }

    /// 当前所选目标地区的地区代码 / 销售地区后缀（按机型分代：iPhone 17+ 代码不同）
    var targetRegionCode: String { preferredTargetRegion.regionCode(forProductType: originalHardwareProductType()) }
    var targetRegionSuffix: String { preferredTargetRegion.regionSuffix(forProductType: originalHardwareProductType()) }

    /// 当前所选目标地区对应的监管型号（无映射时为 nil，如 iPad 选非美地区）
    var expectedTargetRegModel: String? {
        let prodType = originalHardwareProductType()
        let ogReg = (self.originalCacheExtraValue(forKey: MGKey.regModelNumber) as? String) ?? (self.cacheExtra[MGKey.regModelNumber] as? String) ?? ""
        return regionalRegulatoryModelNumber(region: preferredTargetRegion, productType: prodType, originalRegModel: ogReg)
    }

    var currentRegionUnlockMode: MGRegionUnlockMode {
        if (self.cacheExtra[MGKey.regionCode] as? String) == targetRegionCode {
            return ((self.cacheExtra[MGKey.regionSysconfig] as? String) == targetRegionSuffix) ? .fullUS : .regionCodeOnly
        }
        return preferredRegionUnlockMode
    }

    /// “修改结果”行显示：完整修改 → 代码·目标后缀·目标监管型号；仅改地区代码 → 代码·原机后缀·原机监管型号（与 applyRegionUnlock 的写入结果一致）
    var regionModifyResultText: String {
        let code = targetRegionCode
        if currentRegionUnlockMode == .fullUS {
            let stagedModel = strVal(forKey: MGKey.regModelNumber)
            let model = expectedTargetRegModel
                ?? (stagedModel.isEmpty ? (originalCacheExtraValue(forKey: MGKey.regModelNumber) as? String) : stagedModel)
                ?? "原机值"
            return "\(code)·\(targetRegionSuffix)·\(model)"
        }
        // 仅改地区代码：后缀与型号恢复为原机值（与 restoreNonUSRegionSysconfig / restoreNonUSRegulatoryModel 一致）
        let prodType = originalHardwareProductType()
        let ogSys = originalCacheExtraValue(forKey: MGKey.regionSysconfig) as? String ?? ""
        let suffix: String
        if !ogSys.isEmpty {
            suffix = (ogSys == "LL/A" && isConfirmedChinaHardwareFromCacheData()) ? "CH/A" : ogSys
        } else if isConfirmedChinaHardwareFromCacheData() {
            suffix = "CH/A"
        } else {
            suffix = strVal(forKey: MGKey.regionSysconfig)
        }
        let ogReg = originalCacheExtraValue(forKey: MGKey.regModelNumber) as? String ?? ""
        let model: String
        if !ogReg.isEmpty {
            if let usModel = usRegulatoryModelNumber(productType: prodType, originalRegModel: ""),
               ogReg == usModel,
               isConfirmedChinaHardwareFromCacheData(),
               let cnModel = chinaRegulatoryModelNumber(productType: prodType) {
                model = cnModel
            } else {
                model = ogReg
            }
        } else if isConfirmedChinaHardwareFromCacheData(),
                  let cnModel = chinaRegulatoryModelNumber(productType: prodType) {
            model = cnModel
        } else {
            model = strVal(forKey: MGKey.regModelNumber)
        }
        let suffixText = suffix.isEmpty ? "原机值" : suffix
        let modelText = model.isEmpty ? "原机值" : model
        return "\(code)·\(suffixText)·\(modelText)"
    }

    func isConfirmedChinaHardwareFromCacheData() -> Bool {
        let savedOrig = NSDictionary(contentsOf: MGURL.savedGestaltURL)
        if case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict, checkWapiSlot: true) {
            if let origFlags = MGCacheDataCoordinator.shared.originalFlags(for: layout, savedOriginalDict: savedOrig) {
                if origFlags.greenTea || origFlags.wapi == true {
                    return true
                }
            }
            if let wOff = layout.wapiOffset, data[wOff] == 1 {
                return true
            }
        }
        return false
    }

    private func restoreNonUSRegionSysconfig() {
        if let ogSys = originalCacheExtraValue(forKey: MGKey.regionSysconfig) as? String, !ogSys.isEmpty {
            if ogSys == "LL/A" && isConfirmedChinaHardwareFromCacheData() {
                self.cacheExtra[MGKey.regionSysconfig] = "CH/A"
            } else {
                self.cacheExtra[MGKey.regionSysconfig] = ogSys
            }
        } else if isConfirmedChinaHardwareFromCacheData() {
            self.cacheExtra[MGKey.regionSysconfig] = "CH/A"
        } else {
            self.cacheExtra.removeObject(forKey: MGKey.regionSysconfig)
        }
    }

    private func restoreNonUSRegulatoryModel() {
        let prodType = originalHardwareProductType()
        if let ogReg = originalCacheExtraValue(forKey: MGKey.regModelNumber) as? String, !ogReg.isEmpty {
            if let usModel = usRegulatoryModelNumber(productType: prodType, originalRegModel: ""),
               ogReg == usModel,
               isConfirmedChinaHardwareFromCacheData(),
               let cnModel = chinaRegulatoryModelNumber(productType: prodType) {
                self.cacheExtra[MGKey.regModelNumber] = cnModel
            } else {
                self.cacheExtra[MGKey.regModelNumber] = ogReg
            }
        } else if isConfirmedChinaHardwareFromCacheData(),
                  let cnModel = chinaRegulatoryModelNumber(productType: prodType) {
            self.cacheExtra[MGKey.regModelNumber] = cnModel
        } else {
            self.cacheExtra.removeObject(forKey: MGKey.regModelNumber)
        }
    }

    func mgRegionRestrictionsBinding() -> Binding<Bool> {
        return Binding<Bool>(
            get: {
                return self.cacheExtra[MGKey.regionCode] as? String == self.targetRegionCode
            },
            set: { enabled in
                self.objectWillChange.send()
                if enabled {
                    self.applyRegionUnlock(mode: self.preferredRegionUnlockMode)
                } else {
                    if let ogCode = self.originalCacheExtraValue(forKey: MGKey.regionCode) as? String, !ogCode.isEmpty {
                        if ogCode == "LL" && self.isConfirmedChinaHardwareFromCacheData() {
                            self.cacheExtra[MGKey.regionCode] = "CH"
                        } else {
                            self.cacheExtra[MGKey.regionCode] = ogCode
                        }
                    } else if self.isConfirmedChinaHardwareFromCacheData() {
                        self.cacheExtra[MGKey.regionCode] = "CH"
                    } else {
                        self.cacheExtra.removeObject(forKey: MGKey.regionCode)
                    }
                    if raveSupported() {
                        self.cacheExtra.removeObject(forKey: MGKey.regionInfo)
                    } else {
                        self.restoreOrRemoveKey(MGKey.regionInfo)
                    }
                    self.restoreNonUSRegionSysconfig()
                    self.restoreNonUSRegulatoryModel()
                }
            }
        )
    }

    func mgRegionUnlockModeBinding() -> Binding<MGRegionUnlockMode> {
        return Binding<MGRegionUnlockMode>(
            get: {
                return self.currentRegionUnlockMode
            },
            set: { newMode in
                self.objectWillChange.send()
                self.preferredRegionUnlockMode = newMode
                if (self.cacheExtra[MGKey.regionCode] as? String) == self.targetRegionCode {
                    self.applyRegionUnlock(mode: newMode)
                }
            }
        )
    }

    func mgTargetRegionBinding() -> Binding<MGTargetRegion> {
        return Binding<MGTargetRegion>(
            get: { self.preferredTargetRegion },
            set: { newRegion in
                let wasOn = self.mgRegionRestrictionsBinding().wrappedValue
                self.objectWillChange.send()
                self.preferredTargetRegion = newRegion
                if wasOn {
                    self.applyRegionUnlock(mode: self.preferredRegionUnlockMode, region: newRegion)
                }
            }
        )
    }

    func applyRegionUnlock(mode: MGRegionUnlockMode, region: MGTargetRegion? = nil) {
        let target = region ?? preferredTargetRegion
        let prodType = originalHardwareProductType()
        let code = target.regionCode(forProductType: prodType)
        let suffix = target.regionSuffix(forProductType: prodType)
        self.cacheExtra[MGKey.regionCode] = code
        switch mode {
        case .fullUS:
            self.cacheExtra[MGKey.regionSysconfig] = suffix
            if !raveSupported(), self.originalCacheExtraValue(forKey: MGKey.regionInfo) != nil {
                self.cacheExtra[MGKey.regionInfo] = suffix
            } else {
                self.cacheExtra.removeObject(forKey: MGKey.regionInfo)
            }
            // Always prefer true factory hardware ProductType so model spoofing never mismatches the target region A-model number
            let ogRegModel = (self.originalCacheExtraValue(forKey: MGKey.regModelNumber) as? String) ?? (self.cacheExtra[MGKey.regModelNumber] as? String) ?? ""
            if let model = regionalRegulatoryModelNumber(region: target, productType: prodType, originalRegModel: ogRegModel) {
                self.cacheExtra[MGKey.regModelNumber] = model
            }
        case .regionCodeOnly:
            if raveSupported() {
                self.cacheExtra.removeObject(forKey: MGKey.regionInfo)
            } else {
                self.restoreOrRemoveKey(MGKey.regionInfo)
            }
            self.restoreNonUSRegionSysconfig()
            self.restoreNonUSRegulatoryModel()
        }
    }


    // MARK: - Dynamic CacheData Resolution & Strictly Gated Bindings

    func canModifyGreenTeaCache() -> Bool {
        if case .success = MGCacheDataCoordinator.shared.resolveValidated(for: mgCurrentDict) {
            return true
        }
        return false
    }

    func canModifyWapiCache() -> Bool {
        if case .success((let layout, _)) = MGCacheDataCoordinator.shared.resolveValidated(for: mgCurrentDict, checkWapiSlot: true),
           layout.wapiOffset != nil {
            return true
        }
        return false
    }

    func isSlotRulesNativeSatisfied(_ rules: [MGSlotRule]) -> Bool {
        guard !rules.isEmpty,
              case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: mgCurrentDict) else {
            return false
        }
        let savedOrig = NSDictionary(contentsOf: MGURL.savedGestaltURL)
        var resolvedAny = false
        for rule in rules {
            guard let slotIdx = layout.featureSlotIndices[rule.key],
                  layout.validateSingleBooleanSlot(slotIdx, in: data) else {
                if rule.required { return false }
                continue
            }
            resolvedAny = true
            guard let origVal = MGCacheDataCoordinator.shared.originalSlotValue(forKey: rule.key, layout: layout, savedOriginalDict: savedOrig),
                  origVal == rule.targetValue else {
                return false
            }
        }
        return resolvedAny
    }

    func isSiriHubConflictActive() -> Bool {
        if (self.cacheExtra[MGKey.siriHub] as? NSNumber)?.intValue == 1 {
            return true
        }
        if case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict),
           let slotIdx = layout.featureSlotIndices[MGKey.siriHub],
           layout.validateSingleBooleanSlot(slotIdx, in: data),
           data[slotIdx * 8] == 1 {
            let savedOrig = NSDictionary(contentsOf: MGURL.savedGestaltURL)
            let origVal = MGCacheDataCoordinator.shared.originalSlotValue(forKey: MGKey.siriHub, layout: layout, savedOriginalDict: savedOrig) ?? false
            return !origVal
        }
        return false
    }

    func isPersonalTranslatorAccidentallyDisabled() -> Bool {
        guard isNativePersonalTranslatorHD() else { return false }
        if let num = self.cacheExtra[MGKey.personalTranslator] as? NSNumber, num.intValue == 0 {
            return true
        }
        if case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict),
           let slotIdx = layout.featureSlotIndices[MGKey.personalTranslator],
           layout.validateSingleBooleanSlot(slotIdx, in: data),
           data[slotIdx * 8] == 0 {
            return true
        }
        return false
    }

    func isAdvAppleIntellConflictActive() -> Bool {
        if isAdvAppleIntellHD() {
            return false
        }
        for key in MGKey.advAppIntellKeys {
            if self.cacheExtra[key] != nil {
                return true
            }
        }
        if case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict) {
            let savedOrig = NSDictionary(contentsOf: MGURL.savedGestaltURL)
            for key in MGKey.advAppIntellKeys {
                if let slotIdx = layout.featureSlotIndices[key],
                   layout.validateSingleBooleanSlot(slotIdx, in: data) {
                    let curVal = (data[slotIdx * 8] == 1)
                    let nativeVal = isAdvAISlotNativeTrue(key, layout: layout, savedOrig: savedOrig)
                    if curVal != nativeVal {
                        return true
                    }
                }
            }
        }
        return false
    }


    func mgChinaRestrictionCacheBinding() -> Binding<Bool> {
        return Binding<Bool>(
            get: {
                guard case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict) else {
                    return false
                }
                return data[layout.greenTeaOffset] == 0 && data[layout.notGreenTeaOffset] == 1
            },
            set: { enabled in
                switch MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict) {
                case .failure(let err):
                    print(L("[!] (mg-cache) 拒绝修改 green-tea：\(err.localizedDescription)"))
                    Alertinator.shared.alert(title: L("动态解析失败，已拒绝修改！"), body: err.localizedDescription)
                case .success((let layout, var data)):
                    let savedOrig = NSDictionary(contentsOf: MGURL.savedGestaltURL)
                    if enabled {
                        data[layout.greenTeaOffset] = 0
                        data[layout.notGreenTeaOffset] = 1
                    } else {
                        if let orig = MGCacheDataCoordinator.shared.originalFlags(for: layout, savedOriginalDict: savedOrig),
                           !(orig.greenTea == false && orig.notGreenTea == true) {
                            data[layout.greenTeaOffset] = orig.greenTea ? 1 : 0
                            data[layout.notGreenTeaOffset] = orig.notGreenTea ? 1 : 0
                        } else {
                            data[layout.greenTeaOffset] = 1
                            data[layout.notGreenTeaOffset] = 0
                        }
                    }

                    let testDict = NSMutableDictionary(dictionary: self.mgCurrentDict)
                    testDict["CacheData"] = data
                    switch layout.validatePlist(testDict) {
                    case .failure(let err):
                        print(L("[!] (mg-cache) 修改后自检未通过，拒绝修改：\(err.localizedDescription)"))
                        Alertinator.shared.alert(title: L("缓存数据校验未通过，已拒绝修改！"), body: err.localizedDescription)
                    case .success:
                        self.objectWillChange.send()
                        self.mgCurrentDict["CacheData"] = data
                    }
                }
            }
        )
    }

    func mgWapiWifiBinding() -> Binding<Bool> {
        return Binding<Bool>(
            get: {
                guard case .success((let layout, let data)) = MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict, checkWapiSlot: true),
                      let wOff = layout.wapiOffset else {
                    return false
                }
                return data[wOff] == 0
            },
            set: { enabled in
                switch MGCacheDataCoordinator.shared.resolveValidated(for: self.mgCurrentDict, checkWapiSlot: true) {
                case .failure(let err):
                    print(L("[!] (mg-cache) 拒绝修改 wapi：\(err.localizedDescription)"))
                    Alertinator.shared.alert(title: L("动态解析失败，已拒绝修改！"), body: err.localizedDescription)
                case .success((let layout, var data)):
                    guard let wOff = layout.wapiOffset else {
                        Alertinator.shared.alert(title: L("动态解析失败，已拒绝修改！"), body: L("当前系统库未能唯一解析 wapi 槽位偏移。"))
                        return
                    }
                    let savedOrig = NSDictionary(contentsOf: MGURL.savedGestaltURL)
                    if enabled {
                        data[wOff] = 0
                    } else {
                        if let orig = MGCacheDataCoordinator.shared.originalFlags(for: layout, savedOriginalDict: savedOrig),
                           let origWapi = orig.wapi,
                           origWapi == true {
                            data[wOff] = 1
                        } else {
                            data[wOff] = 1
                        }
                    }

                    let testDict = NSMutableDictionary(dictionary: self.mgCurrentDict)
                    testDict["CacheData"] = data
                    switch layout.validatePlist(testDict, checkWapiSlot: true) {
                    case .failure(let err):
                        print(L("[!] (mg-cache) 修改后自检未通过，拒绝修改：\(err.localizedDescription)"))
                        Alertinator.shared.alert(title: L("缓存数据校验未通过，已拒绝修改！"), body: err.localizedDescription)
                    case .success:
                        self.objectWillChange.send()
                        self.mgCurrentDict["CacheData"] = data
                        if enabled {
                            Alertinator.shared.alert(title: L("无线局域网改 Wi-Fi 重要提示"), body: MGMsg.wapiToWifi)
                        }
                    }
                }
            }
        )
    }
    
    // MARK: particular non-binded modifications
    // Disabled permanently by anti-bootloop security audit (SEC-M3-01): blind regex CacheData slicing causes soft-bricks.
    func mgSetiPadOS(enable: Bool) -> Bool {
        print("[!] (mg) blocked unsafe mgSetiPadOS regex CacheData mutation")
        return false
    }
}
