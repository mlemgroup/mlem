//
//  View+FadesAtVerticalBar.swift
//  Mlem
//
//  Created by Sjmarf on 2026-12-26.
//

import SwiftUI

private struct VerticalBarFade: ViewModifier {
    @Environment(\.toolbarVerticalEdge_) private var toolbarVerticalEdge

    var length: CGFloat = 16

    func body(content: Content) -> some View {
        content
        // Ensures the leading/trailing item clears the fade
        .contentMargins(.leading, toolbarVerticalEdge == .leading ? length : 0, for: .scrollContent)
        .contentMargins(.trailing, toolbarVerticalEdge == .trailing ? length : 0, for: .scrollContent)
        .mask {
            HStack(spacing: 0) {
                if toolbarVerticalEdge == .leading {
                    fade(from: .leading, to: .trailing)
                }
                Rectangle()
                if toolbarVerticalEdge == .trailing {
                    fade(from: .trailing, to: .leading)
                }
            }
            .padding(.leading, toolbarVerticalEdge == .leading ? 0 : -500)
            .padding(.trailing, toolbarVerticalEdge == .trailing ? 0 : -500)
        }
    }

    private func fade(from start: UnitPoint, to end: UnitPoint) -> some View {
        LinearGradient(colors: [.clear, .black], startPoint: start, endPoint: end)
            .frame(width: length)
    }
}

extension View {
    public func fadesAtVerticalBar(length: CGFloat = 16) -> some View {
        modifier(VerticalBarFade(length: length))
    }
}
