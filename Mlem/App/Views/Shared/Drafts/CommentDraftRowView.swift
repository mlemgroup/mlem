//
//  CommentDraftRowView.swift
//  Mlem
//
//  Created by Eric Andrews on 2026-11-27.
//

import SwiftUI
import MlemMiddleware
import Dependencies

struct CommentDraftRowView: View {
    
    @Environment(DraftsTracker.self) var draftsTracker
    @Environment(AppState.self) var appState
    @Environment(NavigationLayer.self) var navigation
    
    @State var draft: CommentDraft
    let inline: Bool
    var onDelete: (() -> Void)?
    
    var body: some View {
        VStack(alignment: .leading, spacing: inline ? Constants.main.compactSpacing : Constants.main.standardSpacing) {
            HStack(alignment: .top) {
                draftDetails
                Spacer()
                delete
            }
            if !inline, let target = draft.target {
                targetPreview(target: target)
            }
            touched
        }
    }
    
    @ViewBuilder
    var draftDetails: some View {
        VStack(alignment: .leading, spacing: Constants.main.compactSpacing) {
            if let author = draft.author {
                FullyQualifiedLabelView(author, labelStyle: .small)
                    .id(author.actorId) // otherwise the icon doesn't update
            }
            
            Text(draft.text)
                .lineLimit(1)
        }
    }
    
    @ViewBuilder
    func targetPreview(target: CommentDraft.Target) -> some View {
        VStack(alignment: .leading, spacing: Constants.main.compactSpacing) {
            switch target {
            case let .post(post):
                Text("Replying to post:")
                    .italic()
                    .foregroundStyle(.themedSecondary)
                    .font(.footnote)
                ExpectedView(post.community) { community in
                    NavigationLink(.post(post)) {
                        FooterLinkView(title: post.title, subtitle: community.fullName)
                    }
                }
            case let .comment(comment):
                Text("Replying to comment:")
                    .italic()
                    .foregroundStyle(.themedSecondary)
                    .font(.footnote)
                ExpectedView(comment.community) { community in
                    NavigationLink(.comment(comment)) {
                        FooterLinkView(title: comment.content.string, subtitle: community.fullName)
                    }
                }
            }
        }
    }
    
    var touched: some View {
        Text(draft.touched.formatted())
            .font(.footnote)
            .foregroundStyle(.themedSecondary)
    }
    
    var delete: some View {
        Button("Delete", icon: .general.delete, role: .destructive) {
            Task {
                do {
                    try draft.delete()
                    onDelete?()
                } catch {
                    handleError(error)
                }
            }
        }
        .labelStyle(.iconOnly)
    }
}
