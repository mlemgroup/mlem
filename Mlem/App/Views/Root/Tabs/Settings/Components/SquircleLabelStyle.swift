//
//  SquircleLabelStyle.swift
//  Mlem
//
//  Created by Sjmarf on 25/08/2024.
//

import SwiftUI

struct SquircleLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .center, spacing: 16) {
            SettingsSquircleView {
                configuration.icon
            }
            .frame(width: Constants.main.settingsIconSize)
            .padding([.vertical, .leading], -2)
            .accessibilityHidden(true)
            configuration.title
        }
    }
}

extension LabelStyle where Self == SquircleLabelStyle {
    static var squircle: SquircleLabelStyle { .init() }
}
