//
//  Post+Extensions.swift
//  Mlem
//
//  Created by Eric Andrews on 2026-01-07.
//

import MlemMiddleware
import SwiftUI

extension Post {
    func shouldShowLoadingSymbol() -> Bool {
        lockedPending || pinnedCommunityPending || pinnedInstancePending || nsfwPending
    }
    
    var shouldHideInFeed: Bool {
        (creator.value_?.shouldHideInFeed ?? false) || (community.value_?.shouldHideInFeed ?? false) || (hidden.value_ ?? false) || purged
    }
    
    func titleWithBadges(communityContext: Community?) -> Text {
        let hasBadges: Bool = removed
            || deleted
            || pinnedInstance
            || (communityContext != nil && pinnedCommunity)
            || locked
        
        return postBadge(active: removed, icon: .lemmy.removed, color: .themedNegative) +
            postBadge(active: deleted, icon: .general.delete, color: .themedNegative) +
            postBadge(active: pinnedInstance, icon: .lemmy.pinned, color: .themedAdministration) +
            postBadge(active: pinnedCommunity && communityContext != nil, icon: .lemmy.pinned, color: .themedModeration) +
            postBadge(active: locked, icon: .lemmy.locked, color: .themedLockAccent) +
            Text(verbatim: "\(hasBadges ? "  " : "")\(title)")
    }
    
    var imageFallback: MediaView.Fallback {
        switch type {
        case .text: .text
        case let .media(url), let .embedded(url, _):
            url.proxyAwarePathExtension?.isMovieExtension ?? false ? .movie : .image
        case .link: .link
        case .poll: .poll
        case .titleOnly: .titleOnly
        }
    }
}
