//
//  CustomKeyView.swift
//  Erosion
//
//  Created by lunginspector on 9/8/26.
//

import SwiftUI

enum MGCustomValueType: String, Codable, CaseIterable {
    case int, string, bool
    
    var label: String {
        switch self {
        case .int: return L("整数 (Int)")
        case .string: return L("字符串 (String)")
        case .bool: return L("布尔值 (Bool)")
        }
    }
}

struct MGCustomKey: Identifiable, Codable, Equatable {
    var id: String { key }
    let key: String
    var valueType: MGCustomValueType
    var value: Int
    var stringValue: String
    var boolValue: Bool
    var isOn: Bool
    
    init(key: String, valueType: MGCustomValueType = .int, value: Int = 1, stringValue: String = "", boolValue: Bool = true, isOn: Bool = true) {
        self.key = key
        self.valueType = valueType
        self.value = value
        self.stringValue = stringValue
        self.boolValue = boolValue
        self.isOn = isOn
    }
    
    enum CodingKeys: String, CodingKey {
        case key, valueType, value, stringValue, boolValue, isOn
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.key = try container.decode(String.self, forKey: .key)
        self.valueType = (try? container.decode(MGCustomValueType.self, forKey: .valueType)) ?? .int
        let decodedInt = (try? container.decode(Int.self, forKey: .value)) ?? 0
        self.value = decodedInt
        self.stringValue = (try? container.decode(String.self, forKey: .stringValue)) ?? "\(decodedInt)"
        self.boolValue = (try? container.decode(Bool.self, forKey: .boolValue)) ?? (decodedInt != 0)
        self.isOn = (try? container.decode(Bool.self, forKey: .isOn)) ?? false
    }
    
    var plistValue: Any {
        switch valueType {
        case .int: return value
        case .string: return stringValue
        case .bool: return boolValue
        }
    }
    
    var displayValue: String {
        switch valueType {
        case .int: return "\(value)"
        case .string: return "\"\(stringValue)\""
        case .bool: return boolValue ? "true" : "false"
        }
    }
}
