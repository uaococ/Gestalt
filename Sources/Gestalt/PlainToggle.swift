//
//  PlainToggle.swift
//  PartyUI
//
//  Created by lunginspector on 3/8/26.
//

import SwiftUI

struct PlainToggle: View {
    var text: String
    var subtitle: String
    var icon: String
    var minVrs: Double
    var maxVrs: Double
    @Binding var isOn: Bool
    
    public init(_ text: String, subtitle: String = "", icon: String = "", minVrs: Double = 0.0, maxVrs: Double = 100.0, isOn: Binding<Bool>) {
        self.text = text
        self.subtitle = subtitle
        self.icon = icon
        self._isOn = isOn
        self.minVrs = minVrs
        self.maxVrs = maxVrs
    }
    
    public var body: some View {
        if doubleSysVrs() >= minVrs && doubleSysVrs() <= maxVrs {
            Toggle(isOn: $isOn) {
                HStack(spacing: 10) {
                    if !icon.isEmpty {
                        Image(systemName: icon)
                            .frame(width: 22, height: 22, alignment: .center)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(text)
                                .font(.body)
                        if !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .tint(.blue)
        }
    }
}

