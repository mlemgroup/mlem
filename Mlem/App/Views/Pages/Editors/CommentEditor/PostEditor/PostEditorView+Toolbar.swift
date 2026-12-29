//
//  PostEditorView+Toolbar.swift
//  Mlem
//
//  Created by Sjmarf on 02/09/2024.
//

import ComponentViews
import SwiftUI

extension PostEditorView {
    enum AddMenuLocation {
        case toolbar, topRow, titleField
    }

    @ToolbarContentBuilder
    var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            CloseButtonView(requiresConfirmation: !canDismiss) {
                dismiss()
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if addMenuLocation == .toolbar {
                addMenu
            }
            if self.sending {
                ProgressView()
            } else {
                sendButton
            }
        }
    }

    @ViewBuilder
    var addMenu: some View {
        Menu("Add", icon: .general.add) {
            Toggle("NSFW Tag", icon: .lemmy.tag, isOn: $hasNsfwTag)
            if postToEdit == nil {
                Button("Crosspost", systemImage: "shuffle") {
                    if let account = targets.last?.account {
                        let newTarget: PostEditorTarget = .init(account: account, onAccountChange: checkSlurFilters)
                        targets.append(newTarget)
                        navigation.openSheet(.communityPicker(api: account.api, callback: { community in
                            newTarget.community = community
                        }))
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    var sendButton: some View {
        Button("Send", icon: postToEdit != nil ? .general.success : .lemmy.send) {
            self.sending = true
            Task { await submit() }
        }
        .disabled(!canSubmit)
        .buttonStyle(.glassProminent)
    }

    // On iPhone Duo, there isn't enough room in the tooblar for the "add" button,
    // so we move it elsewhere, depending on where there's space.
    // See the screenshots on this PR: https://github.com/mlemgroup/mlem/pull/3190
    var addMenuLocation: AddMenuLocation {
        if toolbarVerticalEdge == nil {
            .toolbar
        } else if postToEdit != nil {
            .topRow
        } else if targets.count > 1 {
            .titleField
        } else if AccountsTracker.main.userAccounts.count <= 1 {
            .topRow
        } else {
            .titleField
        }
    }
}
