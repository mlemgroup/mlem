//
//  HandleThreadiverseLinksModifier+Http.swift
//  Mlem
//
//  Created by Sjmarf on 2026-12-27.
//

import MlemMiddleware
import SwiftUI

extension HandleThreadiverseLinksModifier {
    private static let instanceMultiplexerDomains: Set<String> = [
        "lemmyverse.link",
        "threadiverse.link",
        "vger.to"
    ]

    func handleHttpUrl(_ url: URL) -> OpenURLAction.Result {
        guard let host = url.host() else {
            openLinkAsWebsite(url: url)
            return .handled
        }

        if url.host() == "canvas.fediverse.events" {
            handleCanvasLink(url: url)
            return .handled
        }
        
        if Self.instanceMultiplexerDomains.contains(host), url.pathComponents.count > 3 {
            var components = URLComponents()
            components.scheme = "https"
            components.host = url.pathComponents[1]
            components.path = "/" + url.pathComponents.dropFirst(2).joined(separator: "/")
            if let newUrl = components.url, let stub = createStub(url: newUrl) {
                navigation.push(.stub(stub))
                return .handled
            }
        }
        
        // If the link is in our threadiverse domain list, push a page to the NavigationStack straight away
        if isThreadiverseHost(host), let stub = createStub(url: url) {
            navigation.push(.stub(stub))
            return .handled
        }
        
        // Super-small instances may not appear in the threadiverse domain list, in which case we show a
        // "Loading..." toast whilst we attempt to work out if it's actually a threadiverse link
        if isProbableThreadiverseLink(url: url) {
            Task {
                await showToastAndResolve(url: url) { url in
                    openLinkAsWebsite(url: url)
                }
            }
            return .handled
        }
        
        // If all else fails, fallback to opening in browser
        openLinkAsWebsite(url: url)
        return .handled
    }

    // swiftlint:disable:next cyclomatic_complexity
    func createStub(url: URL) -> ContentStub? {
        let components = Array(url.pathComponents.dropFirst())
        if components.isEmpty, let host = url.host() {
            return .instance(InstanceStub(api: appState.firstApi, actorId: .instance(host: host)))
        }
        switch components.first {
        case "u":
            return .person(PersonStub(api: appState.firstApi, url: url))
        case "c":
            // Handle links that look like this:
            // https://piefed.social/c/politics/p/1385905/will-the-supreme-court-hand-government-contractors-blanket-immunity
            if components.count > 4, components[2] == "p" {
                let newUrl = url.removingPathComponents().appendingPathComponent("post/\(components[3])")
                return .post(PostStub(api: appState.firstApi, url: newUrl))
            } else {
                return .community(CommunityStub(api: appState.firstApi, url: url))
            }
        case "post":
            return handlePostLink(url: url)
        case "comment":
            return .comment(CommentStub(api: appState.firstApi, url: url))
        case "community":
            // E.g.
            // https://nord.pub/community/lookup/games/lemmy.world
            guard components.count == 4, components[1] == "lookup" else { return nil }
            guard let handle = try? CommunityHandle(username: components[2], host: components[3]) else { return nil }
            return .community(.init(api: appState.firstApi, handle: handle))
        case "user":
            // E.g.
            // https://nord.pub/user/lookup/sjmarf/lemmy.ml
            guard components.count == 4, components[1] == "lookup" else { return nil }
            guard let handle = try? PersonHandle(username: components[2], host: components[3]) else { return nil }
            return .person(.init(api: appState.firstApi, handle: handle))
        default:
            return nil
        }
    }

    private func handlePostLink(url: URL) -> ContentStub? {
        // Handles links that look like this:
        // https://piefed.social/post/2376868#comment_12898985
        let components = Array(url.pathComponents.dropFirst())
        if let fragment = url.fragment()?.trimmingPrefix("comment_") {
            let newUrl = url.removingPathComponents().appendingPathComponent("comment/\(fragment)")
            return .comment(CommentStub(api: appState.firstApi, url: newUrl))
        } else if components.count == 2 {
            return .post(PostStub(api: appState.firstApi, url: url))
        } else if components.count == 3 || (components.count == 4 && components[2] == "comment") {
            let newUrl = url.removingPathComponents().appendingPathComponent("comment/\(url.lastPathComponent)")
            return .comment(CommentStub(api: appState.firstApi, url: newUrl))
        } else {
            return nil
        }
    }

    private func isProbableThreadiverseLink(url: URL) -> Bool {
        guard let host = url.host else { return false }
        if host.hasSuffix("reddit.com") { return false }

        let components = Array(url.pathComponents.dropFirst())

        guard components.count >= 2 else { return false }
        guard ["u", "c", "post", "comment"].contains(components[0]) else { return false }

        // Ensure that KBin links are excluded
        guard components[1].first != "@" else { return false }

        return true
    }

    private func handleCanvasLink(url: URL) {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var queryItems = components?.queryItems ?? []
        queryItems.append(.init(name: "fediverse-auth[exchanger]", value: "mlem://fediverse-auth/login"))
        components?.queryItems = queryItems
        guard let newUrl = components?.url else {
            assertionFailure()
            openLinkAsWebsite(url: url)
            return
        }
        openLinkAsWebsite(url: newUrl)
    }
}
