//
//  TweaksView.swift
//  Gestalt
//
//  Created by lunginspector on 8/26/26.
//

import SwiftUI


/// Gestalt Tab：直接平铺 MobileGestalt 修改的全部内容，不再经过中间入口页。
struct TweaksView: View {
    var body: some View {
        NavigationStack {
            GestaltView()
        }
    }
}
