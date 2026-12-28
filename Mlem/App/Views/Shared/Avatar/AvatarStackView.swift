//
//  AvatarStackView.swift
//  Mlem
//
//  Created by Sjmarf on 08/05/2024.
//

import SwiftUI

struct AvatarStackView: View {
    let urls: [URL?]
    let fallback: MediaView.Fallback
    
    let height: CGFloat
    let spacing: CGFloat
    let outlineWidth: CGFloat
    
    var showPlusIcon: Bool = false
    
    var body: some View {
        AvatarStackLayout(idealSpacing: spacing + 2 * outlineWidth) {
            ForEach(Array(urls.enumerated()), id: \.offset) { _, url in
                outlined(avatarView(url: url))
            }
            if showPlusIcon {
                outlined(plusIconView.frame(width: height, height: height))
            }
        }
        .compositingGroup()
    }
    
    private func outlined(_ content: some View) -> some View {
        content
            .padding(outlineWidth)
            .background {
                Circle()
                    .padding(-2 * outlineWidth)
                    .blendMode(.destinationOut)
            }
    }
    
    @ViewBuilder
    var plusIconView: some View {
        Image(icon: .general.add)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .symbolRenderingMode(.hierarchical)
            .symbolVariant(.circle.fill)
            .foregroundStyle(.secondary, Color(uiColor: .tertiaryLabel))
    }
    
    @ViewBuilder
    func avatarView(url: URL?) -> some View {
        CircleCroppedImageView(
            url: url,
            frame: height,
            fallback: fallback
        )
        .aspectRatio(contentMode: .fill)
    }
}

private struct AvatarStackLayout: Layout {
    let idealSpacing: CGFloat
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let itemSize = avatarSize(subviews)
        // The last avatar takes up `itemSize.width` pixels. All others take up `spacing` pixels.
        let idealWidth = CGFloat(max(subviews.count - 1, 0)) * idealSpacing + itemSize.width

        let width = max(itemSize.width, min(idealWidth, proposal.width ?? idealWidth))

        return .init(width: width, height: itemSize.height)
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let itemSize = avatarSize(subviews)

        let spacing: CGFloat
        if subviews.count > 1 {
            // Work backwards from the `idealWidth` calculation in `sizeThatFits` to get the spcaing
            let unclampedSpacing = (bounds.width - itemSize.width) / CGFloat(subviews.count - 1)
            spacing = max(0, min(idealSpacing, unclampedSpacing))
        } else {
            spacing = 0
        }

        for (index, subview) in subviews.enumerated() {
            subview.place(
                at: .init(x: bounds.minX + CGFloat(index) * spacing, y: bounds.midY),
                anchor: .leading,
                proposal: .init(itemSize)
            )
        }
    }
    
    private func avatarSize(_ subviews: Subviews) -> CGSize {
        subviews.first?.sizeThatFits(.unspecified) ?? .zero
    }
}
