//
//  Post+Conformance.swift
//  MlemMiddleware
//
//  Created by Eric Andrews on 2026-01-07.
//

import Foundation
import Nuke
import Rest

// MARK: CacheIdentifiable

public extension Post {
    var cacheId: Int { id }
}

// MARK: FeedLoadable

public extension Post {
    typealias FilterType = PostFilterType
    
    static func == (lhs: Post, rhs: Post) -> Bool {
        lhs.actorId == rhs.actorId
    }
    
    func sortVal(sortType: FeedLoaderSort.SortType) -> FeedLoaderSort {
        switch sortType {
        case .new:
            .new(created)
        case .top:
            .top(score: self.votes.value?.total ?? 0)
        }
    }
}

// MARK: ImagePrefetchProviding

extension Post: ImagePrefetchProviding {
    public var type: PostType {
        if let poll {
            return .poll(poll)
        }
        // post with URL: image, embedded, or link
        if let linkUrl {
            if let embeddedMediaUrl {
                return .embedded(embeddedMediaUrl, originalLink: linkUrl)
            }
            
            if linkIsMedia == true {
                return .media(linkUrl)
            }

            // if image, return image link, otherwise return thumbnail
            if linkUrl.isMedia {
                return .media(linkUrl)
            }
            return .link(.init(content: linkUrl, thumbnail: thumbnailUrl, label: embed?.title ?? title))
        }

        // otherwise text, but post.body needs to be present, even if it's an empty string
        if let postBody = content {
            return .text(postBody)
        }

        return .titleOnly
    }
    
    func parseLoopEmbeds() async {
        if let loopsUrl = await linkUrl?.parseEmbeddedLoops() {
            _ = await Task { @MainActor in
                embeddedMediaUrl = loopsUrl
            }.result
        }
    }
    
    public func imageRequests(configuration config: PrefetchingConfiguration) async -> [ImageRequest] {
        var ret: [ImageRequest] = .init()
        
        // handle loops.video embedding
        if config.embedLoops {
            await parseLoopEmbeds()
        }
        
        switch type {
        case var .media(url), var .embedded(url, _):
            // media/embedded media: only load the media
            if case let .limited(size) = config.imageSize {
                url = url.withIconSize(size)
            }
            ret.append(ImageRequest(url: url, priority: .high))
        case let .link(link):
            // websites: load image and favicon
            if config.fetchFavicons, let url = link.favicon {
                ret.append(ImageRequest(url: url))
            }
            if var url = link.thumbnail {
                if case let .limited(size) = config.imageSize {
                    url = url.withIconSize(size)
                }
                ret.append(ImageRequest(url: url, priority: .high))
            }
        default:
            break
        }
        // preload user and community avatars--fetching both because we don't know which we'll need, but these are super tiny
        // so it's probably not an API crime, right?
        if let avatarSize = config.avatarSize {
            if let communityAvatarLink = community.value_?.avatar {
                ret.append(ImageRequest(url: communityAvatarLink.withIconSize(avatarSize)))
            }
            
            if let userAvatarLink = creator.value_?.avatar {
                ret.append(ImageRequest(url: userAvatarLink.withIconSize(avatarSize)))
            }
        }
        
        return ret
    }
}

// MARK: SelectableContentProviding

public extension Post {
    var selectableContent: String? {
        if let content {
            "\(title)\n\n\(content)"
        } else {
            title
        }
    }
}

// MARK: ContentIdentifiable

public extension Post {
    static var modelTypeId: ContentType { .post }
}

// MARK: Resolvable

public extension Post {
    /// Returns a `URL` that can be resolved by another `ApiClient`.
    func resolvableUrl(from instance: ContentModelUrlType) -> URL {
        switch instance {
        case .host: actorId.url
        case .provider: .post(host: api.host, id: id)
        }
    }
    
    @inlinable
    var allResolvableUrls: [URL] {
        ContentModelUrlType.allCases.map { resolvableUrl(from: $0) }
    }
}

// MARK: Sharable

public extension Post {
    func url() -> URL { api.baseUrl.appending(path: "post/\(id)") }
}

// MARK: InteractableProviding

public extension Post {
    var downvotesEnabled: Bool {
        api.downvotesEnabled
    }
}

// MARK: PersonContentProviding

public extension Post {
    var userContent: PersonContent { .init(wrappedValue: .post(self)) }
}

// MARK: CanModerateProviding

public extension Post {
    var canModerate: Bool {
        guard let myPersonModerates = api.myPerson?.moderates else { return false }
        return myPersonModerates(.id(communityId)) || api.isAdmin
    }
}

// MARK: ReportableProviding

public extension Post {
    func report(reason: String) async throws {
        try await api.reportPost(id: id, reason: reason)
    }
}

// MARK: OwnershipProviding

public extension Post {
    func isOwnContent(myPersonId: Int) -> Bool {
        creatorId == myPersonId
    }
}

// MARK: Snapshots

public extension Post {
    func takeSnapshot1() -> Post1Snapshot {
        .init(actorId: actorId,
              id: id,
              creatorId: creatorId,
              communityId: communityId,
              created: created,
              title: title,
              content: content,
              linkUrl: linkUrl,
              linkIsMedia: linkIsMedia,
              embed: embed,
              poll: poll,
              nsfw: nsfw,
              thumbnailUrl: thumbnailUrl,
              updated: updated,
              languageId: languageId,
              altText: altText,
              deleted: deleted,
              removed: removed,
              pinnedCommunity: pinnedCommunity,
              pinnedInstance: pinnedInstance,
              locked: locked
        )
    }
}
