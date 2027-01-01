//
//  File.swift
//  MlemMiddleware
//
//  Created by Sjmarf on 2025-06-06.
//

import Foundation

internal extension LemmyConnection {
    func getPerson(id: Int) async throws -> Person3Snapshot {
        let response = try await performingForEndpoint { endpoint in
            LemmyReadPersonRequest(
                endpoint: endpoint,
                personId: id,
                username: nil,
                sort: .new,
                page: 1,
                limit: 1,
                communityId: nil,
                savedOnly: nil
            )
        }
        return try .init(from: response)
    }
    
    func getPerson(url: URL) async throws -> Person2Snapshot {
        let result = try await resolve(url: url)
        switch result {
        case let .person(person):
            return person
        default:
            throw ApiClientError.noEntityFound
        }
    }
    
    func getPerson(username: String) async throws -> Person3Snapshot {
        let response = try await performingForEndpoint { endpoint in
            LemmyReadPersonRequest(
                endpoint: endpoint,
                personId: nil,
                username: username,
                sort: nil,
                page: nil,
                limit: nil,
                communityId: nil,
                savedOnly: nil
            )
        }
        return try .init(from: response)
    }

    func getPerson(handle: PersonHandle) async throws -> Person2Snapshot {
        if handle.host == self.baseUrl.host() {
            // Required to fix https://github.com/mlemgroup/mlem/issues/2341
            let response = try await performingForEndpoint { endpoint in
                LemmyReadPersonRequest(
                    endpoint: endpoint,
                    personId: nil,
                    username: handle.username,
                    sort: nil,
                    page: 1,
                    limit: 1,
                    communityId: nil,
                    savedOnly: nil
                )
            }
            return try .init(from: response.personView)
        }
        let response = try await performingForEndpoint { endpoint in
            LemmyResolveObjectRequest(endpoint: endpoint, q: handle.description(withPrefix: true))
        }
        switch try ResolvedContent(from: response) {
        case let .person(person):
            return person
        default:
            throw ApiClientError.noEntityFound
        }
    }
    
    /// `filter` can be set to `.local` from 0.19.4 onwards.
    func searchPeople(
        query: String,
        pageInfo: PageInfo,
        filter: ListingType = .all,
        sort: PersonSortType
    ) async throws -> PagedResponse<Person2Snapshot> {
        try await processingForEndpoint { endpoint in
            switch endpoint {
            case .v3:
                guard let sortType = sort.v3ApiType else {
                    throw ApiClientError.featureUnsupported
                }
                let request = LemmySearchRequest(
                    endpoint: .v3,
                    q: query,
                    communityId: nil,
                    communityName: nil,
                    creatorId: nil,
                    type_: .users,
                    sort: sortType,
                    listingType: filter.apiType,
                    page: try pageInfo.cursor.requirePageNumber,
                    limit: pageInfo.limit,
                    postTitleOnly: false,
                    searchTerm: query,
                    creatorUsername: nil,
                    timeRangeSeconds: nil,
                    titleOnly: false,
                    postUrlOnly: nil,
                    showNsfw: nil,
                    pageCursor: nil
                )
                let response = try await self.perform(request, endpoint: .v3)
                let persons = (response.persons ?? response.users) ?? []
                return try PagedResponse.fromLemmyV3(
                    pageInfo: pageInfo,
                    items: try persons.map { try .init(from: $0) },
                    nextCursor: nil
                )
            case .v4:
                guard let sortType = sort.v4ApiType else {
                    throw ApiClientError.featureUnsupported
                }
                guard let listingType = filter.personApiType else {
                    throw ApiClientError.featureUnsupported
                }
                let request = LemmyListPersonsRequest(
                    type_: listingType,
                    sort: sortType,
                    searchTerm: query,
                    searchTitleOnly: nil,
                    communityId: nil,
                    pageCursor: try pageInfo.cursor.requireCursorString,
                    limit: pageInfo.limit
                )
                let response = try await self.perform(request, endpoint: .v4)
                return try .init(from: response) { try .init(from: $0) }
            }
        }
    }
    
    @discardableResult
    func blockPerson(id: Int, block: Bool) async throws -> Person2Snapshot {
        let response = try await performingForEndpoint { endpoint in
            LemmyUserBlockPersonRequest(endpoint: endpoint, personId: id, block: block)
        }
        switch response {
        case let .lemmyBlockPersonResponse(response):
            return try .init(from: response.personView)
        case let .lemmyPersonResponse(response):
            return try .init(from: response.personView)
        }
    }
    
    @discardableResult
    func banPersonFromCommunity(
        personId: Int,
        communityId: Int,
        ban: Bool,
        removeContent: Bool,
        reason: String?,
        expires: Date? = nil
    ) async throws -> Person1Snapshot {
        let expiryTimestamp: Int?
        if let expires {
            expiryTimestamp = Int(expires.timeIntervalSince1970)
        } else {
            expiryTimestamp = nil
        }
        let response = try await performingForEndpoint { endpoint in
            LemmyBanFromCommunityRequest(
                endpoint: endpoint,
                communityId: communityId,
                personId: personId,
                ban: ban,
                removeData: removeContent,
                reason: reason,
                expires: expiryTimestamp,
                removeOrRestoreData: removeContent,
                expiresAt: expiryTimestamp
            )
        }
        switch response {
        case let .lemmyBanFromCommunityResponse(response):
            guard response.banned == ban else { throw ApiClientError.unsuccessful }
            return try .init(from: response.personView.person)
        case let .lemmyPersonResponse(response):
            return try .init(from: response.personView.person)
        }
    }
    
    @discardableResult
    func banPersonFromInstance(
        personId: Int,
        ban: Bool,
        removeContent: Bool,
        reason: String?,
        expires: Date? = nil
    ) async throws -> Person2Snapshot {
        let expiryTimestamp: Int?
        if let expires {
            expiryTimestamp = Int(expires.timeIntervalSince1970)
        } else {
            expiryTimestamp = nil
        }
        let response = try await performingForEndpoint { endpoint in
            LemmyBanFromSiteRequest(
                endpoint: endpoint,
                personId: personId,
                ban: ban,
                removeData: removeContent,
                reason: reason,
                expires: expiryTimestamp,
                removeOrRestoreData: removeContent,
                expiresAt: expiryTimestamp
            )
        }
        return try .init(from: response.personView)
    }
    
    func purgePerson(id: Int, reason: String?) async throws {
        let response = try await performingForEndpoint { endpoint in
            LemmyPurgePersonRequest(endpoint: endpoint, personId: id, reason: reason)
        }
        guard response.success else { throw ApiClientError.unsuccessful }
    }
    
    func getContent(
        authorId id: Int,
        sort: PersonContentSortType,
        pageInfo: PageInfo,
        savedOnly: Bool? = nil,
        communityId: Int? = nil
    ) async throws -> (person: Person3Snapshot, posts: [Post2Snapshot], comments: [Comment2Snapshot], nextLocation: PageLocation) {
        let response = try await performingForEndpoint { endpoint in
            if endpoint == .v4 {
                // TODO: Use LemmyListPersonContentRequest here
                throw ApiClientError.featureUnsupported
            }
            return LemmyReadPersonRequest(
                endpoint: endpoint,
                personId: id,
                username: nil,
                sort: sort.v3ApiType,
                page: try pageInfo.cursor.requirePageNumber,
                limit: pageInfo.limit,
                communityId: nil,
                savedOnly: savedOnly
            )
        }

        let posts: [Post2Snapshot] = try response.posts?.map { try .init(from: $0) } ?? []
        let comments: [Comment2Snapshot] = try response.comments?.map { try .init(from: $0) } ?? []

        let nextLocation: PageLocation

        if posts.count < pageInfo.limit && comments.count < pageInfo.limit {
            nextLocation = .end
        } else {
            nextLocation = .at(try pageInfo.cursor.stepForward())
        }

        return try (
            person: .init(from: response),
            posts: posts,
            comments: comments,
            nextLocation: nextLocation
        )
    }

    func getCombinedContent(
        authorId id: Int,
        pageInfo: PageInfo
    ) async throws -> PagedResponse<PersonContentSnapshot> {
        let response = try await performingForEndpoint { endpoint in
            if endpoint == .v3 {
                throw ApiClientError.featureUnsupported
            }
            return LemmyListPersonContentRequest(
                type_: .all,
                personId: id,
                username: nil,
                communityId: nil,
                communityName: nil,
                pageCursor: try pageInfo.cursor.requireCursorString,
                limit: pageInfo.limit
            )
        }

        return try .init(from: response) { try .init(from: $0) }
    }
    
    func getMyPerson() async throws -> (person: Person4Snapshot?, instance: Instance3Snapshot, blocks: BlockListSnapshot?) {
        let rawContext = try await getRawContextWithCaching()
        var person: Person4Snapshot?
        var blocks: BlockListSnapshot?
        if let myUser = rawContext.myUser {
            person = try .init(from: myUser)
            blocks = try .init(from: myUser)
        }
        
        return try (
            person: person,
            instance: .init(from: rawContext.site),
            blocks: blocks
        )
    }
    
    func deleteAccount(password: String, deleteContent: Bool) async throws {
        let response = try await performingForEndpoint { endpoint in
            LemmyDeleteAccountRequest(
                endpoint: endpoint,
                password: password,
                deleteContent: deleteContent,
                totp2faToken: nil
            )
        }
        guard response.success else {
            throw ApiClientError.unsuccessful
        }
    }

    func editNote(id: Int, content: String?) async throws {
        throw ApiClientError.featureUnsupported
    }

    func editProfile(details: ProfileDetails) async throws {
        let response = try await performingForEndpoint { endpoint in
            LemmySaveUserSettingsRequest(
                endpoint: endpoint,
                showNsfw: nil,
                blurNsfw: nil,
                autoExpand: nil,
                showScores: nil,
                theme: nil,
                defaultSortType: nil,
                defaultListingType: nil,
                interfaceLanguage: nil,
                avatar: details.avatar?.absoluteString ?? "",
                banner: details.banner?.absoluteString ?? "",
                displayName: details.displayName ?? "",
                email: nil,
                bio: details.description,
                matrixUserId: details.matrixUserId,
                showAvatars: nil,
                sendNotificationsToEmail: nil,
                botAccount: nil,
                showBotAccounts: nil,
                showReadPosts: nil,
                discussionLanguages: nil,
                openLinksInNewTab: nil,
                infiniteScrollEnabled: nil,
                postListingMode: nil,
                enableKeyboardNavigation: nil,
                enableAnimatedImages: nil,
                collapseBotComments: nil,
                showUpvotes: nil,
                showDownvotes: nil,
                showUpvotePercentage: nil,
                defaultPostSortType: nil,
                defaultPostTimeRangeSeconds: nil,
                defaultItemsPerPage: nil,
                defaultCommentSortType: nil,
                showMedia: nil,
                lowBandwidthMode: nil,
                blockingKeywords: nil,
                animatedImagesEnabled: nil,
                privateMessagesEnabled: nil,
                showScore: nil,
                autoMarkFetchedPostsAsRead: nil,
                hidePostsWithMedia: nil,
                showPersonVotes: nil
            )
        }
        guard response.success else {
            throw ApiClientError.unsuccessful
        }
    }
    
    func editAccountSettings(
        showNsfw: Bool?,
        showScores: Bool?,
        theme: String?,
        defaultListingType: ListingType?,
        interfaceLanguage: String?,
        avatar: String?,
        banner: String?,
        displayName: String?,
        email: String?,
        bio: String?,
        matrixUserId: String?,
        showAvatars: Bool?,
        sendNotificationsToEmail: Bool?,
        botAccount: Bool?,
        showBotAccounts: Bool?,
        showReadPosts: Bool?,
        discussionLanguages: [Int]?,
        openLinksInNewTab: Bool?,
        blurNsfw: Bool?,
        autoExpand: Bool?,
        infiniteScrollEnabled: Bool?,
        postListingMode: PostFeedViewMode?,
        enableKeyboardNavigation: Bool?,
        enableAnimatedImages: Bool?,
        collapseBotComments: Bool?,
        showUpvotes: Bool?,
        showDownvotes: Bool?,
        showUpvotePercentage: Bool?
    ) async throws {

        let response = try await performingForEndpoint { endpoint in
            var discussionLanguages = discussionLanguages
            if endpoint == .v4, let discussionLanguages_ = discussionLanguages {
                // Mlem expects discussionLanguages = [] to enable all languages.
                //
                // On Lemmy 0.19, removing the "undetermined" discussion language isn't possible.
                // Despite the warning in the official UI, if you omit it from this request, the backend adds it back:
                //
                // https://github.com/LemmyNet/lemmy/blob/0.19.21/crates/db_schema/src/impls/actor_language.rs#L72-L80
                //
                // If the user has ONLY the undetermined discussion language enabled, Lemmy 0.19 treates this as enabling
                // *all* languages. So, Mlem's expected behaviour is satisfied on Lemmy 0.19.
                //
                // ----------
                //
                // This all changed in Lemmy 1.0. On that version, "undetermined" can be removed:
                // https://github.com/LemmyNet/lemmy/commit/96e4621cb800fd5468fdd2294a75a6bceec76a28
                //
                // This allows the language array to be empty, which causes Lemmy to show no content. Mlem's UI doesn't
                // support that state yet, and I'm not sure whether we should. So, we're faking the 0.19 behaviour here,
                // by adding all languages to the array. See #3162
                if discussionLanguages_.isEmpty {
                    discussionLanguages = try await self.getRawContextWithCaching().site.allLanguages.map(\.id)
                } else {
                    discussionLanguages = discussionLanguages_ + [.undefinedLanguageId]
                }
            }
            return LemmySaveUserSettingsRequest(
                endpoint: endpoint,
                showNsfw: showNsfw,
                blurNsfw: blurNsfw,
                autoExpand: autoExpand,
                showScores: showScores,
                theme: theme,
                defaultSortType: nil,
                defaultListingType: defaultListingType?.apiType,
                interfaceLanguage: interfaceLanguage,
                avatar: avatar,
                banner: banner,
                displayName: displayName,
                email: email,
                bio: bio,
                matrixUserId: matrixUserId,
                showAvatars: showAvatars,
                sendNotificationsToEmail: sendNotificationsToEmail,
                botAccount: botAccount,
                showBotAccounts: showBotAccounts,
                showReadPosts: showReadPosts,
                discussionLanguages: discussionLanguages,
                openLinksInNewTab: openLinksInNewTab,
                infiniteScrollEnabled: infiniteScrollEnabled,
                postListingMode: postListingMode?.apiType,
                enableKeyboardNavigation: enableKeyboardNavigation,
                enableAnimatedImages: enableAnimatedImages,
                collapseBotComments: collapseBotComments,
                showUpvotes: showUpvotes,
                showDownvotes: showDownvotes.map { .init(showVotes: $0) },
                showUpvotePercentage: showUpvotePercentage,
                defaultPostSortType: nil,
                defaultPostTimeRangeSeconds: nil,
                defaultItemsPerPage: nil,
                defaultCommentSortType: nil,
                showMedia: nil,
                lowBandwidthMode: nil,
                blockingKeywords: nil,
                animatedImagesEnabled: nil,
                privateMessagesEnabled: nil,
                showScore: nil,
                autoMarkFetchedPostsAsRead: nil,
                hidePostsWithMedia: nil,
                showPersonVotes: nil
            )
        }
        guard response.success else {
            throw ApiClientError.unsuccessful
        }
    }
}
