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
    @Dependency(\.draftsTracker) var draftsTracker
    
    @Environment(AppState.self) var appState
    
    @State var draft: CommentDraft
    let active: Bool
    let inline: Bool
    var onDelete: (() -> Void)?
    
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading) {
                authorAndTarget
                
                Text(draft.text)
                    .lineLimit(1)
                
                Text(draft.touched.formatted())
                    .font(.footnote)
                    .foregroundStyle(.themedSecondary)
            }
            Spacer()
            delete
        }
    }
    
    var authorAndTarget: some View {
        VStack(alignment: .leading) {
            if let author = draft.author {
                FullyQualifiedLabelView(author, labelStyle: .small)
                    .id(author.actorId) // otherwise the icon doesn't update
            }
            
            if !inline, let target = draft.target {
                switch target {
                case let .post(post):
                    HStack(spacing: 0) {
                        Text(String(localized: "Post to") + " ")
                        ExpectedView(post.community) { community in
                            FullyQualifiedLabelView(community, labelStyle: .small)
                        }
                    }
                } else if let comment = draft.targetComment {
                    HStack(spacing: 0) {
                        Text(String(localized: "Reply to") + " ")
                        ExpectedView(comment.creator) { creator in
                            FullyQualifiedLabelView(creator, labelStyle: .small)
                        }
                    }
                }
            }
        }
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
