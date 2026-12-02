//
//  AppInfo.swift
//  Gestalt
//
//  Created by lunginspector on 9/12/26.
//

import SwiftUI
import UIKit

enum AppInfo {
    public static var appVersion: String {
        return Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0"
    }
    public static var appBuild: String {
        return Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
    }
}
