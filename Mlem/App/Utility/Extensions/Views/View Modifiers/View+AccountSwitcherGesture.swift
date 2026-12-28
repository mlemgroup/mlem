//
//  View+AccountSwitcherGesture.swift
//  Mlem
//
//  Created by Eric Andrews on 2025-09-03.
//

import SwiftUI

struct AccountSwitcherGesture: ViewModifier {
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.toolbarVerticalEdge_) var toolbarVerticalEdge

    let tabReselectTracker: TabReselectTracker
    let navigationModel: NavigationModel
    
    @GestureState private var dragGestureActive: Bool = false
    @State var switcherOpened: Bool = false
    @State var dragCompleted: Bool = false
    
    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                DragGesture()
                    .updating($dragGestureActive) { _, state, _ in
                        state = true
                    }
                    .onChanged { value in
                        if (UIScreen.main.bounds.height - value.startLocation.y) < 80,
                           value.translation.height < -100,
                           !switcherOpened {
                            switcherOpened = true
                            tabReselectTracker.blockTabSwitch = true
                            navigationModel.openSheet(.quickSwitcher)
                            
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                tabReselectTracker.blockTabSwitch = false
                            }
                        }
                    },
                isEnabled: isEnabled
            )
            .onChange(of: dragGestureActive) {
                if !dragGestureActive {
                    switcherOpened = false
                }
            }
    }

    private var isEnabled: Bool {
        !UIDevice.isPad && horizontalSizeClass == .compact && toolbarVerticalEdge == nil
    }
}

extension View {
    func withAccountSwitcherGesture(tabReselectTracker: TabReselectTracker, navigationModel: NavigationModel) -> some View {
        modifier(AccountSwitcherGesture(tabReselectTracker: tabReselectTracker, navigationModel: navigationModel))
    }
}
