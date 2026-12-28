//
//  HandleLemmyLinksModifier.swift
//  Mlem
//
//  Created by Sjmarf on 25/06/2024.
//

import MlemMiddleware
import SafariServices
import SwiftUI

/// Modifier that overrides the `openURL` environment variable and attempts to open threadiverse links in-app.
struct HandleThreadiverseLinksModifier: ViewModifier {
    @Environment(NavigationLayer.self) var navigation
    @Environment(ToastModel.self) var toastModel
    @Environment(AppState.self) var appState
    
    @State var pendingMailToUrl: URL?
    
    func body(content: Content) -> some View {
        content
            .environment(\.openURL, OpenURLAction(handler: didReceiveURL))
            .onChange(of: navigation.model?.pendingOpenURL) { _, url in
                if let url {
                    navigation.model?.pendingOpenURL = nil
                    _ = didReceiveURL(url)
                }
            }
            .alert("Open Mail App", item: $pendingMailToUrl) { url in
                Button("Cancel", role: .cancel) {}
                Button("Open") {
                    UIApplication.shared.open(url)
                }
            } message: { _ in
                Text("Would you like to open this email address in your mail app?")
            }
    }
    
    @MainActor func didReceiveURL(_ url: URL) -> OpenURLAction.Result {
        // TODO: Consider handling links to alternative frontends such as `old.lemmy.world` or `oldsh.itjust.works`.
        
        switch url.scheme {
        case "http", "https":
            return handleHttpUrl(url)
        case "mlem-handle":
            if let stub = handleMlemHandleUrl(url) {
                navigation.push(.stub(stub))
            }
            return .handled
        case "mailto":
            handleMailToUrl(url)
            return .handled
        case nil:
            // LemmyMarkdownUI parses the `/c/comm@example.com` and `!comm@example.com` link formats into regular links,
            // so those don't need to be handled in this method. However, it doesn't parse links written in the format
            // [Some text](/c/comm@example.com), which is a format that lemmy-ui supports. Those links are handled here.
            // Later, it might be better to move that into LemmyMarkdownUI, but I think we'd need to modify the core
            // cmark code rather than just the extensions, which isn't ideal.
            
            if let newUrl = createLemmyUrlFromShortcut(parts: url.pathComponents), let stub = createStub(url: newUrl) {
                navigation.push(.stub(stub))
                return .handled
            }
            
            openLinkAsWebsite(url: url)
            return .handled
        default:
            openLinkAsWebsite(url: url)
            return .handled
        }
    }

    // Creates https://example.com/c/comm from /c/comm@example.com or example.com/c/comm
    func createLemmyUrlFromShortcut(parts: [String]) -> URL? {
        var parts = parts
        
        var components = URLComponents()
        components.scheme = "https"
        
        if parts[0] != "/" {
            guard parts.count == 3 else { return nil }
            guard parts[1] == "c" || parts[1] == "u" else { return nil }
            components.host = parts[0]
            components.path = "/\(parts[1])/\(parts[2])"
        } else {
            parts.removeFirst()
            guard parts.count == 2 else { return nil }
            guard parts[0] == "c" || parts[0] == "u" else { return nil }
            let fullNameParts = parts[1].split(separator: "@")
            components.host = String(fullNameParts[1])
            components.path = "/\(parts[0])/\(fullNameParts[0])"
        }
        return components.url
    }

    func showToastAndResolve(url: URL, fallback: @escaping (URL) -> Void) async {
        guard let sanitizedUrl = createStub(url: url)?.url else {
            assertionFailure()
            return
        }

        let toastId = toastModel.add(.loading())
        var output: (any Sharable)?
        do {
            output = try await appState.firstApi.resolve(url: sanitizedUrl)
        } catch {
            output = nil
            handleError(error, silent: true)
        }
        if output == nil {
            // Retry on local instance, which is needed if there is a federation boundary
            output = try? await ApiClient.getApiClient(
                url: url.removingPathComponents(),
                username: nil
            ).resolve(url: url)
        }

        if let person = output as? Person {
            navigation.push(.person(person))
        } else if let community = output as? Community {
            navigation.push(.community(community))
        } else if let post = output as? Post {
            navigation.push(.post(post))
        } else if let comment = output as? Comment {
            navigation.push(.comment(comment))
        } else {
            fallback(url)
        }
        toastModel.removeToast(id: toastId)
    }

    func isThreadiverseHost(_ host: String) -> Bool {
        MlemStats.main.hosts.contains(host)
    }
}

func openLinkAsWebsite(url: URL) {
    @Setting(\.links_openInBrowser) var openLinksInBrowser
    
    if let scheme = url.scheme, scheme.hasPrefix("http"), !openLinksInBrowser {
        Task { @MainActor in
            let viewController = SFSafariViewController(url: url, configuration: .default)
            UIApplication.shared.firstKeyWindow?.rootViewController?.topMostViewController().present(viewController, animated: true)
        }
    } else {
        UIApplication.shared.open(url)
    }
}

private extension SFSafariViewController.Configuration {
    /// The default settings used in this application
    static var `default`: Self {
        let configuration = Self()
        @Setting(\.links_readerMode) var openLinksInReaderMode
        configuration.entersReaderIfAvailable = openLinksInReaderMode
        return configuration
    }
}
