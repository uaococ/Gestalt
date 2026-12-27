// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import UIKit

let device = UIDevice.current
let fm = FileManager.default
var weOnADebugBuild = false

@main
struct GestaltApp: App {
    @StateObject private var model = AppModel()
    var body: some Scene {
        WindowGroup {
            NavigationStack { GestaltView() }
                .environmentObject(model)
                .environment(\.locale, Locale(identifier: "zh-Hans"))
                .tint(.blue)
                .background(Color(.systemGroupedBackground).ignoresSafeArea())
                .onAppear { group = wq.getAppGroup() }
                .overlay {
                    if model.isRespringing {
                        RespringView().brightness(-1.0).ignoresSafeArea()
                    }
                }
        }
    }
}
