//
//  DeviceInfoHelpers.swift
//  Gestalt
//
//  Created by lunginspector on 8/14/26.
//

import Foundation

import UIKit

let vrs = ProcessInfo.processInfo.operatingSystemVersion
// rave is the internal codename for ios 27
func raveSupported() -> Bool {
    // Skadz 2026-11-08:
    //   we're updating to worse_query which is at the moment a 0day
    //   add back in and update whenever it gets patched ig
    return vrs.majorVersion >= 27
}

func isSupported() -> Bool {
    // Skadz 2026-11-08:
    //   we're updating to worse_query which is at the moment a 0day
    //   add back in and update whenever it gets patched ig
    return true
    
//    if (vrs.majorVersion == 26 && vrs.minorVersion < 7) || raveSupported() {
//        return true
//    }
//    return false
}

/// Returns `true` if the current iOS version/build patches `worse_query` (26.7.3+, 27.3 beta 2+ / final, 27.4+, or 28+).
func isWorseQueryPatchedOS() -> Bool {
    return isPatchedWorseQueryOS(version: vrs, build: buildNumber())
}

/// Returns `true` specifically on iOS 27.3 beta 1 (`24C503*`), where `worse_query` remains unpatched.
func isIOS27_3Beta1() -> Bool {
    return vrs.majorVersion == 27 && vrs.minorVersion == 3 && !isWorseQueryPatchedOS()
}

/// Evaluates whether the supplied OS version and build string correspond to a build where `worse_query` is patched.
func isPatchedWorseQueryOS(version: OperatingSystemVersion, build: String) -> Bool {
    if version.majorVersion > 27 {
        return true
    }
    if version.majorVersion == 27 {
        if version.minorVersion > 3 {
            return true
        }
        if version.minorVersion == 3 {
            if version.patchVersion > 0 {
                return true
            }
            let normalizedBuild = build.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if normalizedBuild.hasPrefix("24C503") {
                return false
            }
            if normalizedBuild.hasPrefix("24C") {
                return true
            }
            return false
        }
        return false
    }
    if version.majorVersion == 26 {
        return version.minorVersion > 7 || (version.minorVersion == 7 && version.patchVersion >= 3)
    }
    return false
}

func doubleSysVrs() -> Double {
    let pieces = [String(vrs.majorVersion), String(vrs.minorVersion)]
    let combined = pieces.joined(separator: ".")
    return Double(combined) ?? 0.0
}



// device info getters
func machineName() -> String {
    var systemInfo = utsname()
    uname(&systemInfo)
    let machineMirror = Mirror(reflecting: systemInfo.machine)
    return machineMirror.children.reduce("") { identifier, element in
        guard let value = element.value as? Int8, value != 0 else { return identifier }
        return identifier + String(UnicodeScalar(UInt8(value)))
    }
}

/// Marketing model name (e.g. "iPhone Air") for the current device; falls back to the machine identifier when unmapped.
func marketingModelName() -> String {
    switch machineName() {
    // iPhone 12
    case "iPhone13,1": return "iPhone 12 mini"
    case "iPhone13,2": return "iPhone 12"
    case "iPhone13,3": return "iPhone 12 Pro"
    case "iPhone13,4": return "iPhone 12 Pro Max"
    // iPhone SE
    case "iPhone12,8": return "iPhone SE (2nd generation)"
    case "iPhone14,6": return "iPhone SE (3rd generation)"
    // iPhone 13
    case "iPhone14,2": return "iPhone 13 Pro"
    case "iPhone14,3": return "iPhone 13 Pro Max"
    case "iPhone14,4": return "iPhone 13 mini"
    case "iPhone14,5": return "iPhone 13"
    // iPhone 14
    case "iPhone14,7": return "iPhone 14"
    case "iPhone14,8": return "iPhone 14 Plus"
    case "iPhone15,2": return "iPhone 14 Pro"
    case "iPhone15,3": return "iPhone 14 Pro Max"
    // iPhone 15
    case "iPhone15,4": return "iPhone 15"
    case "iPhone15,5": return "iPhone 15 Plus"
    case "iPhone16,1": return "iPhone 15 Pro"
    case "iPhone16,2": return "iPhone 15 Pro Max"
    // iPhone 16
    case "iPhone17,1": return "iPhone 16 Pro"
    case "iPhone17,2": return "iPhone 16 Pro Max"
    case "iPhone17,3": return "iPhone 16"
    case "iPhone17,4": return "iPhone 16 Plus"
    case "iPhone17,5": return "iPhone 16e"
    // iPhone 17
    case "iPhone18,1": return "iPhone 17 Pro"
    case "iPhone18,2": return "iPhone 17 Pro Max"
    case "iPhone18,3": return "iPhone 17"
    case "iPhone18,4": return "iPhone Air"
    case "iPhone18,5": return "iPhone 17e"
    // iPhone 18 (19,1/19,5, 19,2/19,6, 19,3/19,7, 19,4/19,8 are regional hardware variants of the same models)
    case "iPhone19,1", "iPhone19,5": return "iPhone 18"
    case "iPhone19,2", "iPhone19,6": return "iPhone 18 Pro"
    case "iPhone19,3", "iPhone19,7": return "iPhone 18 Pro Max"
    case "iPhone19,4", "iPhone19,8": return "iPhone Duo"
    // iPad Pro (11-inch / 12.9-inch, 3rd-6th generation)
    case "iPad13,4", "iPad13,5", "iPad13,6", "iPad13,7": return "iPad Pro 11-inch (3rd generation)"
    case "iPad13,8", "iPad13,9", "iPad13,10", "iPad13,11": return "iPad Pro 12.9-inch (5th generation)"
    case "iPad14,3", "iPad14,4": return "iPad Pro 11-inch (4th generation)"
    case "iPad14,5", "iPad14,6": return "iPad Pro 12.9-inch (6th generation)"
    // iPad Air
    case "iPad13,16", "iPad13,17": return "iPad Air (5th generation)"
    case "iPad14,8", "iPad14,9": return "iPad Air 11-inch (M2)"
    case "iPad14,10", "iPad14,11": return "iPad Air 13-inch (M2)"
    case "iPad15,3", "iPad15,4": return "iPad Air 11-inch (M3)"
    case "iPad15,5", "iPad15,6": return "iPad Air 13-inch (M3)"
    case "iPad16,8", "iPad16,9": return "iPad Air 11-inch (M4)"
    case "iPad16,10", "iPad16,11": return "iPad Air 13-inch (M4)"
    // iPad mini
    case "iPad16,1", "iPad16,2": return "iPad mini (A17 Pro)"
    case "iPad19,1", "iPad19,2": return "iPad mini (A20 Pro)"
    // iPad Pro (M4 / M5)
    case "iPad16,3", "iPad16,4": return "iPad Pro 11-inch (M4)"
    case "iPad16,5", "iPad16,6": return "iPad Pro 13-inch (M4)"
    case "iPad17,1", "iPad17,2": return "iPad Pro 11-inch (M5)"
    case "iPad17,3", "iPad17,4": return "iPad Pro 13-inch (M5)"
    // iPad (A16)
    case "iPad15,7", "iPad15,8": return "iPad (A16)"
    default: return machineName()
    }
}

func buildNumber() -> String {
    var versString = [CChar](repeating: 0, count: 16)
    var versStringLen = size_t(versString.count - 1)
    let res = sysctlbyname("kern.osversion", &versString, &versStringLen, nil, 0)
    if res == 0, let buildNum = String(validatingUTF8: versString) {
        return buildNum
    }
    return L("未知")
}

func isPad() -> Bool {
    return UIDevice.current.userInterfaceIdiom == .pad
}

func isRunningInLiveContainer() -> Bool {
    if let lcHome = ProcessInfo.processInfo.environment["LC_HOME_PATH"], !lcHome.isEmpty {
        return true
    }
    return Bundle.main.bundlePath.contains("LiveContainer")
}
