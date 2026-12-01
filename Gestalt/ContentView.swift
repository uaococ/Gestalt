//
//  ContentView.swift
//  Gestalt
//
//  Created by lunginspector on 8/14/26.
//

import SwiftUI


struct ContentView: View {
    @StateObject private var store = GestaltStore.shared

    var body: some View {
        NavigationStack {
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
                            color: .orange
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }

                MGInspectorView(store: store)
            }
            .navigationTitle("Gestalt")
            .onAppear {
                store.ensureLiveDictLoaded()
            }
        }
    }
}

#Preview {
    ContentView()
}
