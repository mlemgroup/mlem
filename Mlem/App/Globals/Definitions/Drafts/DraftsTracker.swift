//
//  DraftsTracker.swift
//  Mlem
//
//  Created by Eric Andrews on 2026-11-25.
//

import Observation
import Dependencies
import MlemMiddleware
import Foundation

class DraftsTracker {
    @Dependency(\.persistenceRepository) private var persistenceRepository
    
    private let commentsIndex: DraftsIndex<CommentDraft>
    
    init() {
        self.commentsIndex = .init(drafts: PersistenceRepository.liveValue.loadCommentDrafts() ?? .init())
    }
    
    public func getAvailableCommentDraftsForTarget(_ target: ActorIdentifier) -> [CommentDraft] {
        commentsIndex.retrieveByTarget(target) ?? .init()
    }
    
    public func getMostRecentDraftForTargetAndAuthor(target: ActorIdentifier, author: ActorIdentifier) -> CommentDraft? {
        commentsIndex.retrieveByTarget(target)?
            .sorted { $0.touched > $1.touched }
            .first { $0.authorActorId == author }
    }
    
    public func saveCommentDraft(_ draft: CommentDraft) async throws {
        try await persistenceRepository.saveCommentDraft(draft)
    }
    
    public func createCommentDraft(
        authorActorId: ActorIdentifier,
        targetActorId: ActorIdentifier,
        language: Locale.Language?,
        text: String
    ) async throws -> CommentDraft {
        let draft: CommentDraft = .init(
            index: commentsIndex,
            authorActorId: authorActorId,
            targetActorId: targetActorId,
            language: language,
            text: text)
        return draft
    }
    
    public func deleteCommentDraft(_ draftId: UUID) async throws {
        commentsIndex.deindex(draftId)
    }
}
