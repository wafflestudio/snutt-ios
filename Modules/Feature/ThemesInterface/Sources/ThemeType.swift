//
//  ThemeType.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Tagged

public enum ThemeType: Codable, Sendable, Equatable, Identifiable {
    public var id: ThemeID {
        switch self {
        case .builtInTheme(let theme):
            theme.id
        case .customTheme(let themeID):
            themeID
        }
    }

    /// 내장된 테마
    case builtInTheme(Theme)
    case customTheme(themeID: ThemeID)
}

extension Theme {
    public var type: ThemeType {
        if isCustom {
            .customTheme(themeID: id)
        } else {
            .builtInTheme(self)
        }
    }
}
