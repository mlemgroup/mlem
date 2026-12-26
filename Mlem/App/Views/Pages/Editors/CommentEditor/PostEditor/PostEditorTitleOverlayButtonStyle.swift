//
//  PostEditorTitleOverlayButtonStyle.swift
//  Mlem
//
//  Created by Sjmarf on 2026-12-26.
//

import SwiftUI

struct PostEditorTitleOverlayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .symbolVariant(.circle.fill)
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.themedAccent)
    }
}
