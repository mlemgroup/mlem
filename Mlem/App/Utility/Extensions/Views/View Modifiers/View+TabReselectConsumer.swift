//
//  View+TabReselectionConsumer.swift
//  Mlem
//
//  Created by Eric Andrews on 2024-05-11.
//

import Foundation
import SwiftUI

struct TabReselectionConsumer: ViewModifier {
    @Environment(TabReselectTracker.self) var tabReselectTracker
    @Environment(NavigationLayer.self) private var navigation: NavigationLayer?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Reselect actions should only trigger when the view is shown, so we track it with this
    @State var displayed: Bool = false
    @State private var id = UUID()
    
    var canHandleInDetail: Bool
    var action: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: tabReselectTracker.flag) {
                // Only execute the action if:
                // - This view is currently displayed (this prevents it from triggering while in a different tab)
                // - Flag is true--combined with the reset() call below, this ensures that only one consumer will consume this action, preventing the behavior where a "dismiss" action also scrolls the previous page
                if displayed, tabReselectTracker.flag, shouldHandle {
                    tabReselectTracker.reset()
                    action()
                }
            }
            .onAppear {
                if !displayed {
                    displayed = true
                    tabReselectTracker.consumers += 1
                }
            }
            .onDisappear {
                if displayed {
                    displayed = false
                    tabReselectTracker.consumers -= 1
                }
                tabReselectTracker.detailClaims.remove(id)
            }
            .onChange(of: wantsDetailClaim, initial: true) {
                if wantsDetailClaim {
                    tabReselectTracker.detailClaims.insert(id)
                } else {
                    tabReselectTracker.detailClaims.remove(id)
                }
            }
    }

    private var wantsDetailClaim: Bool {
        displayed && isInDetailColumn && canHandleInDetail
    }

    private var shouldHandle: Bool {
        if isInDetailColumn {
            canHandleInDetail || horizontalSizeClass == .compact
        } else if navigation?.detailLayer != nil {
            tabReselectTracker.detailClaims.isEmpty
        } else {
            true
        }
    }

    private var isInDetailColumn: Bool {
        navigation?.sidebarLayer != nil
    }
}

extension View {
    func onReselectTab(canHandleInDetail: Bool = true, action: @escaping () -> Void) -> some View {
        modifier(TabReselectionConsumer(canHandleInDetail: canHandleInDetail, action: action))
    }
}
