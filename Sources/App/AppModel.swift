// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var isRespringing = false
    func confirmRespring(title: String) {
        Alertinator.shared.alert(title: title, body: "确认后将注销当前设备！", actionLabel: "确认注销", action: { [weak self] in self?.respring() })
    }
    func respring() {
        guard !isRespringing else { return }
        isRespringing = true
    }
}
