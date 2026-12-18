//
//  NoticeScene.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import SharedUIComponents
import SwiftUI

public struct NoticeScene: View {
    let title: String
    let content: String

    public init(title: String, content: String) {
        self.title = title
        self.content = content
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                SharedUIComponentsAsset.catError.swiftUIImage
                VStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 17, weight: .bold))
                    Text(content)
                        .font(.system(size: 14))
                        .multilineTextAlignment(.center)
                    Spacer().frame(height: 4)
                    NavigationLink {
                        UserSupportScene()
                    } label: {
                        Text(SettingsStrings.noticeSendFeedback)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(SharedUIComponentsAsset.cyan.swiftUIColor)
                            .clipShape(.capsule)
                    }
                }
            }
            .padding(.horizontal, 48)
        }
    }
}

#Preview {
    NoticeScene(title: "서비스 점검 중", content: "더 나은 서비스를 위해 점검 중이에요.\n잠시 후 다시 시도해주세요.")
}
