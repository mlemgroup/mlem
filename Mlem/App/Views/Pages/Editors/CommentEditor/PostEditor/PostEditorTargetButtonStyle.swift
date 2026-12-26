//
//  PostEditorTargetButtonStyle.swift
//  Mlem
//
//  Created by Sjmarf on 2026-12-26.
//

import SwiftUI

struct PostEditorTargetButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxHeight: .infinity)
            .frame(minHeight: 28)
            .padding(.vertical, 4)
            .padding(.horizontal, 8)
            .background(.themedSecondaryGroupedBackground, in: .rect(cornerRadius: Constants.main.standardSpacing))
    }
}
