#if FEATURE_LECTURE_DIARY
//
//  AnalyticsModifier.swift
//  SNUTT
//
//  Copyright © 2025 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies
import SwiftUI
import SwiftUIUtility

extension View {
    /// Logs once per screen entry. Unlike `AnalyticsScreenModifier`, it is not logged again
    /// when a fullScreenCover on top of this screen is dismissed.
    func analyticsScreen(_ screen: AnalyticsScreen) -> some View {
        onLoad {
            Dependency(\.analyticsLogger).wrappedValue.logScreen(screen)
        }
    }
}
#endif
