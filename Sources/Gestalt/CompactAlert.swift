//
//  CompactAlert.swift
//  PartyUI
//
//  Created by lunginspector on 4/5/26.
//

import SwiftUI

enum cornerRad {
    static var component: CGFloat {
        if #available(iOS 19.0, *) { return 18 } else { return 12 }
    }
    static var platter: CGFloat {
        if #available(iOS 19.0, *) { return 26 } else { return 18 }
    }
}

struct CompactAlert: View {
    var title = ""
    var symbol = ""
    var text: String
    var color = Color.accentColor
    
    public var body: some View {
        HStack(spacing: 10) {
            if !symbol.isEmpty {
                Image(systemName: symbol)
                    .imageScale(.large)
            }
            VStack(alignment: .leading) {
                if !title.isEmpty {
                    Text(title)
                        .font(.body)
                        .fontWeight(.medium)
                }
                Text(text)
                    .font(!title.isEmpty ? .caption : .body)
            }
        }
        .foregroundStyle(color)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(color.opacity(0.2), in: .rect(cornerRadius: cornerRad.platter))
    }
}
