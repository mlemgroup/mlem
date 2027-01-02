//
//  CommentDraft.swift
//  Mlem
//
//  Created by Eric Andrews on 2026-12-01.
//

import Observation
import Foundation
import MlemMiddleware
import Dependencies

@Observable
final class CommentDraft: DraftProviding {
    enum ResolutionState {
        case notStarted, resolving, succeeded, failed
    }
    
    enum Target {
        case comment(Comment)
        case post(Post)
    }
    
    @ObservationIgnored
    @Dependency(\.persistenceRepository) private var persistenceRepository
    
    private(set) weak var index: DraftsIndex<CommentDraft>?
    
    let draftId: UUID
    private(set) var touched: Date
    private(set) var authorActorId: ActorIdentifier
    let targetActorId: ActorIdentifier
    private(set) var language: Locale.Language?
    private(set) var text: String
    
    private(set) var author: UserAccount?
    private(set) var target: Target?
    
    private(set) var resolved: ResolutionState = .notStarted
    
    public init(
        index: DraftsIndex<CommentDraft>,
        authorActorId: ActorIdentifier,
        targetActorId: ActorIdentifier,
        language: Locale.Language?,
        text: String
    ) async throws {
        self.index = index
        self.draftId = UUID()
        self.touched = .now
        self.authorActorId = authorActorId
        self.targetActorId = targetActorId
        self.language = language
        self.text = text
        
        try await persistenceRepository.saveCommentDraft(self)
        index.index(self)
    }
    
    func setIndex(to newIndex: DraftsIndex<CommentDraft>) {
        guard index == nil else {
            assertionFailure("Cannot reassign index")
            return
        }
        self.index = newIndex
    }
    
    func resolve() async throws {
        resolved = .resolving
        
        guard let author = AccountsTracker.main.userAccounts.first(where: { $0.actorId == authorActorId }) else {
            assertionFailure("Failed to find author in user accounts")
            resolved = .failed
            return
        }
        Task { @MainActor in
            self.author = author
        }
        
        let target = try await author.api.resolve(url: targetActorId.url)
        Task { @MainActor in
            if let comment = target as? Comment {
                self.target = .comment(comment)
            } else if let post = target as? Post {
                self.target = .post(post)
            } else {
                assertionFailure("Target for comment draft failed to resolve to Comment or Post")
                resolved = .failed
                return
            }
            resolved = .succeeded
        }
    }
    
    func save(
        author: UserAccount,
        language: Locale.Language?,
        text: String
    ) async throws {
        guard let index else {
            assertionFailure("Cannot update without index")
            return
        }

        let previousAuthor: ActorIdentifier? = author.actorId != self.authorActorId ? self.authorActorId : nil

        self.touched = .now
        self.author = author
        self.authorActorId = author.actorId
        self.language = language
        self.text = text

        try await persistenceRepository.saveCommentDraft(self)
        index.reindex(self, previousTarget: nil, previousAuthor: previousAuthor)
    }
    
    func delete() throws {
        guard let index else {
            assertionFailure("Cannot delete without index")
            return
        }
        
        try persistenceRepository.deleteCommentDraft(self.draftId)
        index.deindex(self.draftId)
    }
    
    // MARK: Coding
    // None of the resolved fields are encoded
    
    enum CodingKeys: String, CodingKey {
        case draftId, touched, authorActorId, targetActorId, language, text
    }
    
    required init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        
        self.draftId = try values.decode(UUID.self, forKey: .draftId)
        self.touched = try values.decode(Date.self, forKey: .touched)
        self.authorActorId = try values.decode(ActorIdentifier.self, forKey: .authorActorId)
        self.targetActorId = try values.decode(ActorIdentifier.self, forKey: .targetActorId)
        self.language = try values.decode(Locale.Language?.self, forKey: .language)
        self.text = try values.decode(String.self, forKey: .text)
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(draftId, forKey: .draftId)
        try container.encode(touched, forKey: .touched)
        try container.encode(authorActorId, forKey: .authorActorId)
        try container.encode(targetActorId, forKey: .targetActorId)
        try container.encode(language, forKey: .language)
        try container.encode(text, forKey: .text)
    }
}
