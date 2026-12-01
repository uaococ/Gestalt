//
//  SettingsView.swift
//  Gestalt
//
//  Created by lunginspector on 8/20/26.
//

import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var mgr: GestaltManager
    @State private var showBackupImporter = false
    @State private var dualVaultReady = false
    @State private var hasWriteAccess = false
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: dualVaultReady ? "checkmark.shield.fill" : "shield.lefthalf.filled")
                            .font(.title3)
                            .foregroundStyle(dualVaultReady ? Color.green : Color.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dualVaultReady ? L("双重原厂安全备份已锁定") : L("本地原厂备份已就绪"))
                                .font(.subheadline.weight(.semibold))
                            Text(dualVaultReady ? L("沙盒备份 + 系统金库双冗余 · SHA-256 已校验（卸载重装不丢失）") : L("已启用 SHA-256 完整性校验与防零字节原位回滚"))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Button {
                            promptGestaltFactoryRestore()
                        } label: {
                            Text("一键恢复原厂配置")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.green.opacity(0.16), in: Capsule())
                                .foregroundStyle(Color.green)
                        }
                        .buttonStyle(.plain)
                        .disabled(!hasWriteAccess && !weOnADebugBuild)
                    }
                    .padding(.vertical, 2)
                } header: {
                    HeaderLabel(L("原厂安全备份"), symbol: "shield.checkered")
                }

                Section {
                    Button("注销设备 (Respring)") {
                        mgr.shouldRespring = true
                    }
                    .foregroundStyle(.black)
                } header: {
                    HeaderLabel("快捷操作", symbol: "gearshape")
                }



                Section {
                    Button("导出当前 MobileGestalt") {
                        if let tempURL = makeTemp(MGURL.fsGestaltURL) {
                            presentShareSheet(with: tempURL)
                        }
                    }
                    .foregroundStyle(.black)
                    Button("导出原始备份 (OriginalGestalt)") {
                        presentShareSheet(with: MGURL.savedGestaltURL)
                    }
                    .foregroundStyle(.black)
                    Button("导入外部原始备份 (.plist)") {
                        showBackupImporter = true
                    }
                    .foregroundStyle(.black)
                    if fm.fileExists(atPath: MGURL.preApplyGestaltURL.path) {
                        Button("导出上次写入前快照 (PreApply)") {
                            presentShareSheet(with: MGURL.preApplyGestaltURL)
                        }
                        .foregroundStyle(.black)
                    }
                    Button("重新生成原始备份") {
                        Alertinator.shared.alert(title: L("警告！"), body: MGMsg.mgResetSavWarn, actionLabel: L("确认覆盖"), action: {
                            try? fm.removeItem(at: MGURL.savedGestaltURL)
                            try? fm.removeItem(at: MGURL.savedGestaltSHA256URL)
                            try? fm.removeItem(at: MGURL.systemVaultGestaltURL)
                            try? fm.removeItem(at: MGURL.systemVaultSHA256URL)
                            MGCacheDataCoordinator.shared.clearRecordedBaselines()
                            GestaltStore.shared.needsGestaltReload = true
                        })
                    }
                    .foregroundStyle(.black)
                    Button("清除并重建缓存") {
                        Alertinator.shared.alert(title: L("确定要彻底重建原厂 MobileGestalt 缓存吗？"), body: MGMsg.mgReset, actionLabel: L("确认重建"), action: {
                            switch mgExecuteCleanCacheRebuild() {
                            case .success:
                                Alertinator.shared.alert(title: L("已准备原厂缓存重建！"), body: MGMsg.mgResetComp, showCancel: false, actionLabel: L("退出并手动重启"), action: { exitinator() })
                            case .failure(let err):
                                Alertinator.shared.alert(title: L("重建缓存失败！"), body: err.localizedDescription)
                            }
                        })
                    }
                    .foregroundStyle(.black)
                    .disabled(!hasWriteAccess && !weOnADebugBuild)
                } header: {
                    HeaderLabel(L("数据备份与导出"), symbol: "loupe")
                }



            }
            .navigationTitle("设置")
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.propertyList],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let first = urls.first else { return }
                    switch mgImportExternalOriginalBackup(from: first) {
                    case .success(let msg):
                        Haptic.shared.play(.soft)
                        GestaltStore.shared.needsGestaltReload = true
                        Alertinator.shared.alert(title: L("导入原始备份成功！"), body: msg)
                    case .failure(let err):
                        Alertinator.shared.alert(title: L("导入原始备份失败！"), body: err.localizedDescription)
                    }
                case .failure(let err):
                    Alertinator.shared.alert(title: L("选择文件失败"), body: err.localizedDescription)
                }
            }
            .onAppear {
                dualVaultReady = mgHasSyncedSystemVault()
                if fm.isWritableFile(atPath: MGURL.fsGestaltURL.path) {
                    hasWriteAccess = true
                } else {
                    let res = wq.grantAccess(path: MGURL.fsGestaltURL.deletingLastPathComponent().path)
                    hasWriteAccess = res.0 || fm.isWritableFile(atPath: MGURL.fsGestaltURL.path)
                }
            }
        }
    }

    private func promptGestaltFactoryRestore() {
        Alertinator.shared.alert(
            title: L("确认一键恢复本机原厂参数？"),
            body: MGMsg.revertConfirm,
            actionLabel: L("确认恢复原厂"),
            action: {
                switch mgExecuteFactoryRestore(alsoResetConfigAndKeypad: false) {
                case .restoredSuccessfully(let details):
                    Haptic.shared.play(.soft)
                    GestaltStore.shared.needsGestaltReload = true
                    Alertinator.shared.alert(
                        title: L("已恢复并校验原厂参数！"),
                        body: details,
                        actionLabel: L("立即注销"),
                        action: { mgr.shouldRespring = true }
                    )
                case .blockedNeedsCleanRebuild(let title, let reason):
                    Alertinator.shared.alert(
                        title: title,
                        body: reason,
                        actionLabel: L("重建系统纯净原厂缓存"),
                        action: {
                            switch mgExecuteCleanCacheRebuild(alsoResetConfigAndKeypad: false) {
                            case .success:
                                Alertinator.shared.alert(
                                    title: L("已准备原厂缓存重建！"),
                                    body: MGMsg.mgResetComp,
                                    showCancel: false,
                                    actionLabel: L("退出并手动重启"),
                                    action: { exitinator() }
                                )
                            case .failure(let err):
                                Alertinator.shared.alert(title: L("重建缓存失败！"), body: err.localizedDescription)
                            }
                        }
                    )
                case .failed(let reason):
                    Alertinator.shared.alert(title: L("还原 MobileGestalt 失败！"), body: reason)
                }
            }
        )
    }
}
