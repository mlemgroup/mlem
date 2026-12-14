//
//  SettingsSquircleView.swift
//  Mlem
//
//  Created by Sjmarf on 2026-12-14.
//

import Icons
import SwiftUI

internal struct SettingsSquircleView<Content: View>: View {
    @Environment(\.colorScheme) var colorScheme

    let content: () -> Content

    init(@ViewBuilder _ content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        GeometryReader { proxy in
            let cornerRadius = proxy.size.width / 4
            content()
                .mask {
                    if proxy.size.height > 30 {
                        LinearGradient(colors: [.black, .black, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                    } else {
                        Color.black
                    }
                }
                .background {
                    if proxy.size.height > 30 {
                        content()
                            .foregroundStyle(.tint)
                            .blur(radius: 3)
                            .blendMode(.multiply)
                    }
                }
                .font(.system(size: proxy.size.width * 0.64))
                .symbolVariant(.fill)
                .foregroundStyle(.themedContrastingLabel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.tint, in: .rect(cornerRadius: cornerRadius))
                .overlay {
                    if colorScheme == .dark {
                        RoundedRectangle(cornerRadius: cornerRadius)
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
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

internal extension SettingsSquircleView where Content == Image {
    init(icon: Icon) {
        self.init {
            Image(icon: icon)
        }
    }
}
