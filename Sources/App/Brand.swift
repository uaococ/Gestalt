// SPDX-License-Identifier: GPL-3.0-only
import Foundation
func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }
enum Brand {
    static let name = "Gestalt"
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0" }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1" }
}
