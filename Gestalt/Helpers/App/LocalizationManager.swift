//
//  LocalizationManager.swift
//  Gestalt
//

import Foundation
import Combine
import SwiftUI

private final class LocalizationBundleState: @unchecked Sendable {
    nonisolated static let shared = LocalizationBundleState()
    private let lock = NSLock()
    private var cachedCode: String = "zh-Hans"
    private var cachedBundle: Bundle = .main

    nonisolated init() {
        reloadFromDefaults()
    }

    nonisolated static func detectSystemLanguageCode() -> String {
        let globalLangs = UserDefaults.standard.volatileDomain(forName: UserDefaults.globalDomain)["AppleLanguages"] as? [String]
        let candidates = (globalLangs?.isEmpty == false) ? globalLangs! : Locale.preferredLanguages
        if let first = candidates.first?.lowercased() {
            if first.hasPrefix("zh") {
                return "zh-Hans"
            }
            return "en"
        }
        return "zh-Hans"
    }

    nonisolated func reloadFromDefaults() {
        let raw = UserDefaults.standard.string(forKey: "appLanguageMode") ?? "zh-Hans"
        let resolved: String
        switch raw {
        case "en":
            resolved = "en"
        case "zh-Hans":
            resolved = "zh-Hans"
        default:
            resolved = Self.detectSystemLanguageCode()
        }
        let bundle: Bundle
        if let path = Bundle.main.path(forResource: resolved, ofType: "lproj"),
           let sub = Bundle(path: path) {
            bundle = sub
        } else {
            bundle = .main
        }
        lock.lock()
        cachedCode = resolved
        cachedBundle = bundle
        lock.unlock()
    }

    nonisolated var snapshot: (code: String, bundle: Bundle) {
        lock.lock()
        defer { lock.unlock() }
        return (cachedCode, cachedBundle)
    }
}

public final class LocalizationManager: ObservableObject {
    public static let shared = LocalizationManager()
    nonisolated public static let defaultsKey = "appLanguageMode"

    @Published public private(set) var refreshID = UUID()

    private init() {
        LocalizationBundleState.shared.reloadFromDefaults()
    }

    nonisolated public static var effectiveLanguageCode: String {
        LocalizationBundleState.shared.snapshot.code
    }

    nonisolated public static var isEnglish: Bool {
        effectiveLanguageCode == "en"
    }

    nonisolated public static var effectiveLocale: Locale {
        Locale(identifier: effectiveLanguageCode)
    }

    public var effectiveLocale: Locale {
        Self.effectiveLocale
    }

    public var isEnglish: Bool {
        Self.isEnglish
    }

    nonisolated public static func localizedKey(_ key: String) -> String {
        guard !key.isEmpty else { return key }
        let snap = LocalizationBundleState.shared.snapshot
        guard snap.code != "zh-Hans" else { return key }
        return snap.bundle.localizedString(forKey: key, value: key, table: nil)
    }
}

@inline(__always)
nonisolated public func L(_ value: String.LocalizationValue) -> String {
    let snap = LocalizationBundleState.shared.snapshot
    return String(
        localized: value,
        bundle: snap.bundle,
        locale: Locale(identifier: snap.code)
    )
}

public extension String {
    nonisolated var loc: String {
        LocalizationManager.localizedKey(self)
    }
}
