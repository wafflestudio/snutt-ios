//
//  SearchFilterChip.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import SwiftUI

/// A capsule chip for an applied search filter, with a trailing icon such as a remove mark.
public struct SearchFilterChip: View {
    private let title: String
    private let foregroundColor: Color
    private let backgroundColor: Color
    private let font: Font
    private let icon: Image
    private let iconSize: CGSize?

    public init(
        title: String,
        foregroundColor: Color,
        backgroundColor: Color,
        font: Font = .system(size: 14),
        icon: Image = Image(systemName: "xmark"),
        iconSize: CGSize? = nil
    ) {
        self.title = title
        self.foregroundColor = foregroundColor
        self.backgroundColor = backgroundColor
        self.font = font
        self.icon = icon
        self.iconSize = iconSize
    }

    public var body: some View {
        HStack(spacing: 5) {
            Text(title)
                .font(font)
                .lineLimit(1)

            iconView
        }
        .foregroundStyle(foregroundColor)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(backgroundColor))
    }

    @ViewBuilder private var iconView: some View {
        if let iconSize {
            icon
                .renderingMode(.template)
                .resizable()
                .frame(width: iconSize.width, height: iconSize.height)
        } else {
            icon
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 16) {
        SearchFilterChip(
            title: "1학년",
            foregroundColor: .white,
            backgroundColor: .blue
        )

        SearchFilterChip(
            title: "디자인과",
            foregroundColor: .white,
            backgroundColor: .teal,
            iconSize: CGSize(width: 10, height: 10)
        )
    }
    .padding()
}
