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

@Observable
class DraftsTracker {
    @ObservationIgnored
    @Dependency(\.persistenceRepository) private var persistenceRepository
    
    private let commentsIndex: DraftsIndex<CommentDraft>
    
    init() {
        self.commentsIndex = .init(drafts: PersistenceRepository.liveValue.loadCommentDrafts() ?? .init())
    }
    
    public var count: Int { commentsIndex.count }
    
    public var commentDrafts: [CommentDraft] {
        commentsIndex.retrieveAll()
    }
    
    public func getCommentDraft(draftId: UUID) -> CommentDraft? {
        commentsIndex.retrieveById(draftId)
    }
    
    public func getCommentDrafts(target: ActorIdentifier) -> [CommentDraft] {
        commentsIndex.retrieveByTarget(target) ?? .init()
    }
    
    public func getMostRecentDraft(target: ActorIdentifier, author: ActorIdentifier) -> CommentDraft? {
        commentsIndex.retrieveByTarget(target)?
            .sorted { $0.touched > $1.touched }
            .first { $0.authorActorId == author }
    }
    
    public func createCommentDraft(
        authorActorId: ActorIdentifier,
        targetActorId: ActorIdentifier,
        language: Locale.Language?,
        text: String
    ) async throws -> CommentDraft {
        let draft: CommentDraft = try await .init(
            index: commentsIndex,
            authorActorId: authorActorId,
            targetActorId: targetActorId,
            language: language,
            text: text)
        return draft
    }
    
    @available(*, deprecated, message: "Access the DraftsTracker from the environment where possible.")
    static var main: DraftsTracker = .init()
}
