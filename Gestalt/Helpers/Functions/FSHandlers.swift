//
//  FSHandlers.swift
//  Gestalt
//
//  Created by lunginspector on 8/19/26.
//

import Foundation
import UIKit

let fsHandlers = FSHandlers()

class FSHandlers {
    private let cacheLock = NSLock()
    private let scanSerialLock = NSLock()
    private var dirPathsCache: [String: [String]] = [:]

    func invalidateCache() {
        cacheLock.lock()
        dirPathsCache.removeAll()
        cacheLock.unlock()
        clearXattrBIDCache()
    }

    func getDirPaths(_ path: String, maxInode: Int64 = 15000000, forceRefresh: Bool = false) -> [String] {
        let normKey = CSStoreEngine.normalizeVarPath(path)

        if !forceRefresh {
            cacheLock.lock()
            if let cached = dirPathsCache[normKey], !cached.isEmpty {
                cacheLock.unlock()
                return cached
            }
            cacheLock.unlock()
        }

        // Single-flight: prevent 5 concurrent views from launching 5 parallel pathleak loops!
        scanSerialLock.lock()
        defer { scanSerialLock.unlock() }

        if !forceRefresh {
            cacheLock.lock()
            if let cached = dirPathsCache[normKey], !cached.isEmpty {
                cacheLock.unlock()
                return cached
            }
            cacheLock.unlock()
        }

        // [测试特性] Try MCM / LaunchServices CSStore2 fast container graph (<50ms) first
        if let fastPaths = CSStoreEngine.shared.containerPaths(forRoot: normKey), fastPaths.count >= 2 {
            print(L("(fs) 已通过 CSStore2 极速映射获取 \(normKey) 下 \(fastPaths.count) 个容器路径"))
            cacheLock.lock()
            dirPathsCache[normKey] = fastPaths
            cacheLock.unlock()
            return fastPaths
        }

        let baselineURL = fm.temporaryDirectory.appendingPathComponent(".baseline_\(UUID().uuidString)")
        var baselineInode: UInt64 = 0

        do {
            try "baseline".write(to: baselineURL, atomically: true, encoding: .utf8)
            var baselineInfo = stat()
            if stat(baselineURL.path, &baselineInfo) == 0 {
                baselineInode = baselineInfo.st_ino
                print(L("(fs) 动态探测本机当前最大 Inode 基线: \(baselineInode)"))
            }
            try? fm.removeItem(at: baselineURL)
        } catch {
            print(L("(fs) 获取动态 Inode 基线失败，回退至预设上限: \(error.localizedDescription)"))
        }

        let userMax = UInt64(max(maxInode, 1_000_000))
        let targetMaxInode: UInt64
        if baselineInode > 0 {
            // Respect userMax (default 15,000,000) so long-used devices with 200M+ cumulative APFS inodes
            // do not hang for 5–6 minutes scanning 0..baselineInode, while still stopping early on fresh devices.
            targetMaxInode = min(baselineInode + 50_000, userMax)
        } else {
            targetMaxInode = userMax
        }
        print(L("(fs) 正在通过多线程 pathleak 枚举目录: \(normKey) (扫描上限: \(targetMaxInode), 本机最大 Inode: \(baselineInode))"))
        let leakedPaths = pathleak(normKey, targetMaxInode) ?? []
        print(L("(fs) pathleak 枚举完成，共找到 \(leakedPaths.count) 个容器路径"))
        if !leakedPaths.isEmpty {
            cacheLock.lock()
            dirPathsCache[normKey] = leakedPaths
            cacheLock.unlock()
        }
        return leakedPaths
    }
    
    func getContainerPath(at containerURL: URL = FSURL.appContainers, forMatch match: String, hashOnly: Bool = false) -> String {
        let normRoot = CSStoreEngine.normalizeVarPath(containerURL.path)
        if normRoot == "/var/mobile/Containers/Data/Application" {
            let (snapLoaded, fastHit) = CSStoreEngine.shared.lookupAppContainer(forBundleID: match)
            if let fastHit, !fastHit.isEmpty {
                let url = URL(fileURLWithPath: fastHit)
                return hashOnly ? url.lastPathComponent : url.path
            }
            // If CSStore2 is active and did not list this app, it is uninstalled/not initialized — do not brute-force!
            if snapLoaded {
                return ""
            }
        }

        let containers = getDirPaths(containerURL.path)
        for path in containers {
            let url = URL(fileURLWithPath: path)
            if let appName = getBIDFromXattr(url) {
                if appName.caseInsensitiveCompare(match) == .orderedSame {
                    if hashOnly {
                        return url.lastPathComponent
                    }
                    return url.path
                }
            }
        }
        print("(fs) failed to get container for \(match)! containers: \(containerURL.path)")
        return ""
    }
    
    func openInFilesApp(_ fileURL: URL) {
        guard var components = URLComponents(url: fileURL, resolvingAgainstBaseURL: false) else { return }
        components.scheme = "shareddocuments"
        guard let filesAppURL = components.url else { return }
        UIApplication.shared.open(filesAppURL)
    }
}

// MARK: - Filesystem Roots (moved from FMRootView.swift, view deleted)

enum FSPaths {
    static let appContainers = "/var/mobile/Containers/Data/Application"
    static var appBundles = "/var/containers/Bundle/Application"
}

enum FSURL {
    static let appContainers = URL(fileURLWithPath: FSPaths.appContainers)
    static var sysGroup = URL(fileURLWithPath: "/var/containers/Shared/SystemGroup")
    static var configProfiles = FSURL.sysGroup.appendingPathComponent("systemgroup.com.apple.configurationprofiles/Library/ConfigurationProfiles")
    static var internalDaemons = URL(fileURLWithPath: "/var/mobile/Containers/Data/InternalDaemon")
    static var appPlugins = URL(fileURLWithPath: "/var/mobile/Containers/Data/PluginKitPlugin")
    static var appGroup = URL(fileURLWithPath: "/var/mobile/Containers/Shared/AppGroup")
    static var systemData = URL(fileURLWithPath: "/var/containers/Data/System")
}

// MARK: - Temp File (moved from FileHelpers.swift, file deleted)

func makeTemp(_ fileURL: URL) -> URL? {
    do {
        let neededAccess = fileURL.startAccessingSecurityScopedResource()
        defer {
            if neededAccess {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }

        let tempURL = URL.temporaryDirectory.appendingPathComponent("\(fileURL.lastPathComponent)")
        if fm.fileExists(atPath: tempURL.path) {
            try fm.removeItem(at: tempURL)
        }
        try fm.copyItem(at: fileURL, to: tempURL)
        return tempURL
    } catch {
        print("(fm) failed to make temp: \(error.localizedDescription)")
    }
    return nil
}

// MARK: - Container Bundle ID Lookup (moved from InfoHelpers.swift, file deleted)

private let xattrBIDCacheLock = NSLock()
private var xattrBIDCache: [String: String] = [:]

func clearXattrBIDCache() {
    xattrBIDCacheLock.lock()
    xattrBIDCache.removeAll()
    xattrBIDCacheLock.unlock()
}

// this is awful
func getBIDFromXattr(_ url: URL) -> String? {
    let normKey = CSStoreEngine.normalizeVarPath(url.path)

    if let fastBID = CSStoreEngine.shared.bundleID(forContainerPath: normKey, allowDiscovery: false),
       !fastBID.isEmpty {
        return fastBID
    }

    xattrBIDCacheLock.lock()
    if let cached = xattrBIDCache[normKey] {
        xattrBIDCacheLock.unlock()
        return cached.isEmpty ? nil : cached
    }
    xattrBIDCacheLock.unlock()

    let wasAlreadyActive = wq.hasActiveAccess(path: url.path)
    let grantRes = wq.grantAccess(path: url.path, requireWrite: false)
    guard grantRes.0 else {
        return nil
    }
    defer {
        if !wasAlreadyActive {
            wq.releaseAccess(path: url.path)
        }
    }

    var buf = [CChar](repeating: 0, count: 512)
    let len = getxattr(url.path, "com.apple.containermanager.identifier", &buf, 511, 0, XATTR_NOFOLLOW)
    if len >= 0 {
        let bid = String(cString: buf)
        if !bid.isEmpty {
            xattrBIDCacheLock.lock()
            xattrBIDCache[normKey] = bid
            xattrBIDCacheLock.unlock()
            return bid
        }
    }

    // Fallback to container metadata plist (useful for iOS 27.2 / AppGroup containers)
    for metaName in [".com.apple.mobile_container_manager.metadata.plist", "com.apple.mobile_container_manager.metadata.plist"] {
        let metaURL = url.appendingPathComponent(metaName)
        if let data = try? Data(contentsOf: metaURL),
           let id = metadataID(from: data), !id.isEmpty {
            xattrBIDCacheLock.lock()
            xattrBIDCache[normKey] = id
            xattrBIDCacheLock.unlock()
            return id
        }
    }
    return nil
}

func metadataID(from data: Data) -> String? {
    let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any]
    return plist?["MCMMetadataIdentifier"] as? String
}
