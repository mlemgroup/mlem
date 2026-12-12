//
//  EmbeddedEditorLabelStyle.swift
//  Mlem
//
//  Created by Eric Andrews on 2026-12-05.
//

import SwiftUI
import Theming

struct EmbeddedEditorLabelStyle: LabelStyle {
    let color: ThemedColor
    let textDisplay: Text?
    
    // callout leading height
    @ScaledMetric(relativeTo: .callout) var height = 21
    
    func makeBody(configuration: Configuration) -> some View {
        Group {
            if let textDisplay {
                textDisplay
            } else {
                configuration.icon
            }
        }
        .foregroundStyle(color)
        .fontDesign(.rounded)
        .fontWeight(.semibold)
        .font(.callout)
        .frame(height: height, alignment: .center)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.2), in: .rect(cornerRadius: Constants.main.barIconCornerRadius))
    }
}

extension LabelStyle where Self == EmbeddedEditorLabelStyle {
    static func embeddedEditor(color: ThemedColor, textDisplay: Text? = nil) -> EmbeddedEditorLabelStyle {
        EmbeddedEditorLabelStyle(color: color, textDisplay: textDisplay)
    }
}
