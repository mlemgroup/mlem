//
//  HandleThreadiverseLinksModifier+MailTo.swift
//  Mlem
//
//  Created by Sjmarf on 2026-12-27.
//

import SwiftUI

extension HandleThreadiverseLinksModifier {
    // If a link in the `user@example.com` format is clicked, it opens in the Mail app
    // immediately for these domains. For all other domains, Mlem will attempt to
    // resolve it as a Lemmy link first.
    private static let emailDomains: Set<String> = [
        "hotmail.com",
        "gmail.com",
        "yahoo.com",
        "icloud.com",
        "outlook.com",
        "zoho.com",
        "aol.com",
        "yandex.com",
        "sky.com",
        "bt.com",
        "btinternet.com"
    ]

    func handleMailToUrl(_ url: URL) {
        // `user@example.com` isn't recognised by Lemmy, and doesn't appear as a clickable link in lemmy-ui.
        // The *correct* syntax is `@user@example.com`, but occasionally someone doesn't know this and
        // types `user@example.com` instead. We handle this case by attempting to parse as a Lemmy link, and
        // falling back to opening the Mail app if that fails.

        let parts = url.absoluteString.trimmingPrefix("mailto:").split(separator: "@")
        guard parts.count == 2 else {
            toastModel.add(.failure("Failed to parse email"))
            return
        }
        let user = String(parts[0])
        let host = String(parts[1])
        
        // For common email domains, show an alert asking if user wants to open mail app
        if Self.emailDomains.contains(host) {
            pendingMailtoURL = url
            showingEmailAlert = true
        } else if isThreadiverseHost(host) {
            // If it's a Lemmy host, try to resolve as a Lemmy user
            Task {
                await showToastAndResolve(url: URL(string: "https://\(host)/u/\(user)")!) { _ in
                    // If resolution fails, show email alert as fallback
                    pendingMailtoURL = url
                    showingEmailAlert = true
                }
            }
        } else {
            // If it's neither a common email domain nor a Lemmy host, show email alert
            pendingMailtoURL = url
            showingEmailAlert = true
        }
    }
}
