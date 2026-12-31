//
//  DraftsView.swift
//  Mlem
//
//  Created by Eric Andrews on 2026-12-26.
//

import SwiftUI

struct DraftsView: View {
    @Environment(DraftsTracker.self) var draftsTracker
    @Environment(NavigationLayer.self) var navigation
    
    var body: some View {
        content
            .themedGroupedBackground()
            .onAppear {
                draftsTracker.commentDrafts.forEach { draft in
                    Task {
                        do {
                            try await draft.resolve()
                        } catch {
                            handleError(error)
                        }
                    }
                }
            }
    }
    
    var content: some View {
        ScrollView {
            VStack(spacing: Constants.main.standardSpacing) {
                ForEach(draftsTracker.commentDrafts, id: \.draftId) { draft in
                    CommentDraftRowView(draft: draft, inline: false)
                        .contentShape(.rect)
                        .onTapGesture {
                            guard let target = draft.target, let author = draft.author else { return }
                            let context: CommentEditorView.Context
                            switch target {
                            case let .comment(comment):
                                context = .comment(comment)
                            case let .post(post):
                                context = .post(post)
                            }
                            navigation.openSheet(.createCommentFromDraft(context, draftAuthor: author, draft: draft))
                        }
                }
                .padding(Constants.main.standardSpacing)
                .background(.themedSecondaryGroupedBackground, in: .rect(cornerRadius: Constants.main.standardSpacing))
            }
            .padding([.horizontal, .bottom], Constants.main.standardSpacing)
        }
        .navigationTitle("Drafts")
    }
}
