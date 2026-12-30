//
//  QuickSwitcherView.swift
//  Mlem
//
//  Created by Eric Andrews on 2024-02-21.
//

import Foundation
import SwiftUI

struct QuickSwitcherView: View {
    @Environment(\.scenePhase) var scenePhase
    @Environment(NavigationLayer.self) var navigation
    @Environment(TabReselectTracker.self) var tabReselectTracker
    
    var body: some View {
        Form {
            AccountListView(isQuickSwitcher: true)
        }
        .onChange(of: scenePhase) {
            // when app moves into background, hide the account switcher. This prevents the app from reopening with the switcher presented.
            if scenePhase != .active, navigation.isTopSheet {
                navigation.dismissSheet()
            }
        }
        .presentationBackground(.themedGroupedBackground)
        .onDisappear {
            tabReselectTracker.blockTabSwitch = false
        }
    }
}
