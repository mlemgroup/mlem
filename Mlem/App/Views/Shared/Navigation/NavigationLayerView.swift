//
//  NavigationLayerView.swift
//  Mlem
//
//  Created by Sjmarf on 28/04/2024.
//

import SwiftUI
import SwiftUIIntrospect
import Theming
import UIKit

struct NavigationLayerView: View {
    @Setting(\.appearance_interfaceStyle) var interfaceStyle

    @State var layer: NavigationLayer

    let hasSheetModifiers: Bool
    var selectedDetent: Binding<PresentationDetent>?
    var onFrameAppear: (() -> Void)?
    
    var body: some View {
        Group {
            if layer.hasNavigationStack {
                NavigationStack(path: $layer.path) {
                    rootView()
                        .id(layer.root.updateCountHash)
                        .environment(\.isRootView, true)
                        .fixedNavigationBarSafeArea()
                        .onAppear { onFrameAppear?() }
                        .navigationDestination(for: NavigationFrame.self) {
                            NavigationFrameView(frame: $0)
                                .environment(\.isRootView, false)
                                .environment(layer)
                                .fixedNavigationBarSafeArea()
                                .onAppear { onFrameAppear?() }
                        }
                }
                .modifier(OptionalPresentationBackgroundModifier(background: layer.root.page.presentationBackground))
            } else {
                rootView()
                    .environment(\.isRootView, true)
            }
        }
        .overlay(alignment: .top) {
            ToastOverlayView(
                shouldDisplayNewToasts: layer.isToastDisplayer && hasSheetModifiers,
                location: .top
            )
            .padding(.top, 8)
            .ignoresSafeArea(edges: layer.isFullScreenCover ? [] : .top)
        }
        .overlay(alignment: .bottom) {
            ToastOverlayView(
                shouldDisplayNewToasts: layer.isToastDisplayer && hasSheetModifiers,
                location: .bottom
            )
            .padding(.bottom, 8)
        }
        .modifier(HandleThreadiverseLinksModifier())
        .environment(layer)
        .preferredColorScheme(preferredColorScheme)
    }
    
    @ViewBuilder
    private func rootView() -> some View {
        if hasSheetModifiers {
            innerRootView().navigationSheetModifiers(for: layer)
        } else {
            innerRootView()
        }
    }

    @ViewBuilder
    private func innerRootView() -> some View {
        if let selectedDetent {
            layer.root.page.sheetView(selectedDetent: selectedDetent)
        } else {
            layer.root.page.view()
        }
    }
    
    private var preferredColorScheme: ColorScheme? {
        @Setting(\.appearance_palette) var colorPalette
        let newStyle: UIUserInterfaceStyle = colorPalette.supportedModes != .unspecified ? colorPalette.supportedModes : interfaceStyle
        
        // The image viewer relies on having a concrete color scheme for the status bar color.
        // Otherwise the status bar will "flash" when the sheet is dismissed
        if layer.isImageViewer, newStyle == .unspecified {
            return UIScreen.main.traitCollection.userInterfaceStyle == .dark ? .dark : .light
        }
        
        return newStyle.colorScheme
    }
}

private struct OptionalPresentationBackgroundModifier: ViewModifier {
    let background: ThemedColor?
    
    func body(content: Content) -> some View {
        if let background {
            content.presentationBackground(background)
        } else {
            content
        }
    }
}

private extension View {
    @ViewBuilder
    func fixedNavigationBarSafeArea() -> some View {
        if #available(iOS 27, *) {
            toolbarMinimizationSafeAreaAdjustment(.disabled, for: .navigationBar)
        } else {
            self
        }
    }
}
