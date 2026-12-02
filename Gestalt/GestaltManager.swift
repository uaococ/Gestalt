//
//  GestaltManager.swift
//  Gestalt
//
//  Created by lunginspector on 8/24/26.
//

import Foundation
import Combine

var build: String {
    L("zh.\(AppInfo.appBuild) 汉化修复版")
}

enum AppMsg {
    static var applied: String { L("请注销设备以使修改生效。") }
    static var unsupported: String { L("非常抱歉，Gestalt 依赖的沙盒逃逸漏洞在当前系统版本中已被修复，请退出应用。") }
}

final class GestaltManager: ObservableObject {
    static let shared = GestaltManager()
    @Published var logOutput = ""
    @Published var shouldRespring = false
    
    init() {}
}
