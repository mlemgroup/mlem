//
//  DraftsIndex.swift
//  Mlem
//
//  Created by Eric Andrews on 2026-11-25.
//

import Foundation
import MlemMiddleware
import Observation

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

class DraftsIndex<Draft: DraftProviding>: Codable {
    private var idIndex: [UUID: Draft]
    private var targetIndex: [ActorIdentifier: [Draft]]
    private var authorIndex: [ActorIdentifier: [Draft]]
    
    public init() {
        self.idIndex = .init()
        self.targetIndex = .init()
        self.authorIndex = .init()
    }
    
    public let persistenceKey: String = "index"
    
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
    
    func clean() {
        idIndex.values.forEach { draft in
            if Date.now.timeIntervalSince(draft.touched) > 2_592_000 { // 30 days
                deindex(draft.draftId)
            }
        }
    }
    
    // MARK: Retrieve
    
    func retrieveById(_ draftId: UUID) -> Draft? {
        idIndex[draftId]
    }
    
    func retrieveByTarget(_ target: ActorIdentifier) -> [Draft]? {
        targetIndex[target]
    }
    
    func retrieveByAuthor(_ author: ActorIdentifier) -> [Draft]? {
        authorIndex[author]
    }
    
    // MARK: Coding
    // only the idIndex is directly encoded; other indices are constructed at runtime from it
    
    enum CodingKeys: String, CodingKey {
        case idIndex
    }
    
    required init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        
        self.idIndex = try values.decode([UUID: Draft].self, forKey: .idIndex)
        
        self.targetIndex = .init()
        self.authorIndex = .init()
        self.idIndex.values.forEach { draft in
            draft.setIndex(to: self)
            self.targetIndex[draft.targetActorId, default: .init()].append(draft)
            self.authorIndex[draft.authorActorId, default: .init()].append(draft)
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(idIndex, forKey: .idIndex)
    }
}
