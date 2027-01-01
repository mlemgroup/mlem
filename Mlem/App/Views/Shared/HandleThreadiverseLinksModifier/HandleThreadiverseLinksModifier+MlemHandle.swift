//
//  HandleThreadiverseLinksModifier+MlemHandle.swift
//  Mlem
//
//  Created by Sjmarf on 2026-12-28.
//

import MlemMiddleware
import SwiftUI

extension HandleThreadiverseLinksModifier {
    func handleMlemHandleUrl(_ url: URL) -> ContentStub? {
        let path = Array(url.pathComponents.dropFirst())
        guard let host = url.host(), path.count == 2 else { return nil }

        switch path[0] {
        case "c":
            guard let handle = try? CommunityHandle(username: path[1], host: host) else { return nil }
            return .community(.init(api: appState.firstApi, handle: handle))
        case "u":
            guard let handle = try? PersonHandle(username: path[1], host: host) else { return nil }
            return .person(.init(api: appState.firstApi, handle: handle))
        default:
            return nil
        }
    }
}
