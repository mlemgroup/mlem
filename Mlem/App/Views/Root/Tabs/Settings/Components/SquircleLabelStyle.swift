//
//  SquircleLabelStyle.swift
//  Mlem
//
//  Created by Sjmarf on 25/08/2024.
//

import SwiftUI

struct SquircleLabelStyle: LabelStyle {
    @Environment(\.colorScheme) var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .center, spacing: 16) {
            configuration.icon
                .font(.system(size: 18))
                .symbolVariant(.fill)
                .foregroundStyle(.themedContrastingLabel)
                .frame(width: Constants.main.settingsIconSize, height: Constants.main.settingsIconSize)
                .background(.tint)
                .overlay {
                    if colorScheme == .dark {
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.35), .white.opacity(0.05)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.75
                            )
                    }
                }
                .clipShape(.rect(cornerRadius: 7))
                .padding([.vertical, .leading], -2)
                .accessibilityHidden(true)
            configuration.title
        }
    }
}

extension LabelStyle where Self == SquircleLabelStyle {
    static var squircle: SquircleLabelStyle { .init() }
}
