//
//  DraftsIndex.swift
//  Mlem
//
//  Created by Eric Andrews on 2026-11-25.
//

import Foundation
import MlemMiddleware
import Observation
import Dependencies

protocol DraftProviding: AnyObject, Codable {
    var draftId: UUID { get }
    var touched: Date { get }
    var targetActorId: ActorIdentifier { get }
    var authorActorId: ActorIdentifier { get }
    
    /// Required for decoding init, should not be called outside of DraftsIndex
    func setIndex(to newIndex: DraftsIndex<Self>)
    
    /// Resolves actorIds to relevant entities using the account affiliated with authorActorId
    func resolve() async throws
}

class DraftsIndex<Draft: DraftProviding> {
    private var idIndex: [UUID: Draft]
    private var targetIndex: [ActorIdentifier: [Draft]]
    private var authorIndex: [ActorIdentifier: [Draft]]
    
    public init(drafts: [Draft]) {
        self.idIndex = .init()
        self.targetIndex = .init()
        self.authorIndex = .init()
        
        drafts.forEach { draft in
            draft.setIndex(to: self)
            self.idIndex[draft.draftId] = draft
            self.targetIndex[draft.targetActorId, default: .init()].append(draft)
            self.authorIndex[draft.authorActorId, default: .init()].append(draft)
        }
    }
    
    // MARK: Update
    
    /// Inserts a new draft into the index
    func index(_ draft: Draft) {
        guard idIndex[draft.draftId] == nil else {
            assertionFailure("Cannot call index() with existing draft")
            return
        }
        
        // create fresh entries
        idIndex[draft.draftId] = draft
        targetIndex[draft.targetActorId, default: .init()].append(draft)
        authorIndex[draft.authorActorId, default: .init()].append(draft)
    }
    
    /// Re-indexes the given draft. If any previous... field is provided, assumes that field has changed and
    /// re-indexes accordingly. If a previous... field is nil, no action will be taken for the relevant indices.
    func reindex(
        _ draft: Draft,
        previousTarget: ActorIdentifier?,
        previousAuthor: ActorIdentifier?) {
            if let previousTarget {
                assert(previousTarget != draft.targetActorId, "previousTarget provided but target unchanged")
                targetIndex[previousTarget]?.removeAll(where: { $0.targetActorId == previousTarget })
                targetIndex[draft.targetActorId, default: .init()].append(draft)
            }
            if let previousAuthor {
                assert(previousAuthor != draft.authorActorId, "previousAuthor provided but target unchanged")
                authorIndex[previousAuthor]?.removeAll(where: { $0.authorActorId == previousAuthor })
                authorIndex[draft.authorActorId, default: .init()].append(draft)
            }
        }
    
    /// Removes the given DraftMetadata from all indices
    func deindex(_ draftId: UUID) {
        guard let draftMetadata = retrieveById(draftId) else { return }
        idIndex.removeValue(forKey: draftId)
        targetIndex[draftMetadata.targetActorId]?.removeAll { $0.draftId == draftId }
        authorIndex[draftMetadata.authorActorId]?.removeAll { $0.draftId == draftId }
    }
    
    // MARK: Retrieve
    
    var count: Int { idIndex.count }
    
    // TODO: this can have a backing array to be faster
    func retrieveAll() -> [Draft] {
        idIndex.values.sorted { $0.touched < $1.touched }
    }
    
    func retrieveById(_ draftId: UUID) -> Draft? {
        idIndex[draftId]
    }
    
    func retrieveByTarget(_ target: ActorIdentifier) -> [Draft]? {
        targetIndex[target]
    }
    
    func retrieveByAuthor(_ author: ActorIdentifier) -> [Draft]? {
        authorIndex[author]
    }
}
