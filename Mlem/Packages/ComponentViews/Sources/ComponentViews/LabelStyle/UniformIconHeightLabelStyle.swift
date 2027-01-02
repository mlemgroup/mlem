//
//  UniformIconHeightLabelStyle.swift
//  ComponentViews
//
//  Created by Eric Andrews on 2026-12-22.
//

import SwiftUI

public struct UniformIconHeightLabelStyle: LabelStyle {
    @Environment(\.font) var font
    
    // Scale icon height based on current font. The Environment font can't just be passed
    // into a @ScaledMetric, so we use a scaling coefficient based on the current height of .body
    @ScaledMetric(relativeTo: .body) var scalingRatio = 1
    var iconHeight: CGFloat {
        (font ?? .body).leadingHeight * scalingRatio
    }
    
    public func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.icon
                .frame(height: iconHeight)
            
            configuration.title
        }
    }
}

public extension LabelStyle where Self == UniformIconHeightLabelStyle {
    /// Label style that enforces a consistent height for icons, respecting font and text size
    static var uniformIconHeight: UniformIconHeightLabelStyle {
        UniformIconHeightLabelStyle()
    }
}
