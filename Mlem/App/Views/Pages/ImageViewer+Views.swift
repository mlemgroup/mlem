//
//  ImageViewer+Views.swift
//  Mlem
//
//  Created by Eric Andrews on 2025-01-18.
//

import SwiftUI
import Icons

extension ImageViewer {
    struct ControlTranslationEffect: GeometryEffect {
        var offset: CGFloat
        var isDismissing: Bool

        var animatableData: CGFloat {
            get { isDismissing ? 0 : offset }
            set { offset = newValue }
        }

        func effectValue(size: CGSize) -> ProjectionTransform {
            return ProjectionTransform(.init(translationX: 0, y: offset))
        }
    }

    @ViewBuilder
    var content: some View {
        ZoomableImageView(
            url: url,
            controlState: controlState,
            scale: $zoomScale,
            offset: $zoomOffset,
            customDragMoved: dragMoved,
            customDragEnded: dragEnded
        ) {
            if enableControlTap, (showControls != .never) || controlState.animationAvailable {
                if controlsShown {
                    hideControls()
                } else {
                    showControls()
                }
            }
        }
        .ignoresSafeArea()
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { newValue in
            viewerSize = newValue
        }
        .offset(y: offset)
        .background(.black)
        .overlay(controlOverlay)
        .overlay(alignment: .topLeading) {
            if showZoomIndicator {
                scaleDisplay
            }
        }
    }
    
    @ViewBuilder
    var controlOverlay: some View {
        VStack {
            if developerMode, devToolsShown {
                devToolsPanel
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, Constants.main.standardSpacing)
                    .modifier(ControlTranslationEffect(offset: -controlOffset, isDismissing: isDismissing))
            }
            Spacer()
            if controlState.animationAvailable {
                playbackBar
                    .padding(.bottom, Constants.main.standardSpacing)
                    .modifier(ControlTranslationEffect(offset: controlOffset, isDismissing: isDismissing))
            }
        }
        .environment(\.colorScheme, .dark)
        .opacity(controlOpacity)
    }
    
    // MARK: Toolbar
    
    var barsShown: Bool { controlsShown && !barsHiddenForDrag }
    
    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        if developerMode {
            ToolbarItem(placement: .topBarTrailing) {
                if barsShown {
                    Button("Toggle Developer Tools", icon: .settings.developerMode) {
                        withAnimation {
                            devToolsShown.toggle()
                        }
                    }
                }
            }
        }
        
        if showCloseButton {
            ToolbarItem(placement: .topBarTrailing) {
                if barsShown {
                    Button(role: .close) {
                        fadeDismiss()
                    }
                }
            }
        }
        
        if controlState.animationAvailable {
            ToolbarItem(placement: .bottomBar) {
                playButton
            }
        }
        
        ToolbarSpacer(.flexible, placement: .bottomBar)
        
        ToolbarItemGroup(placement: .bottomBar) {
            saveButton
            shareButton
            quickLookButton
        }
        
        ToolbarSpacer(.flexible, placement: .bottomBar)
        
        if controlState.audioAvailable {
            ToolbarItem(placement: .bottomBar) {
                muteButton
            }
        }
    }
    
    @ViewBuilder
    var devToolsPanel: some View {
        VStack(alignment: .leading, spacing: Constants.main.halfSpacing) {
            let imageType: String = url.proxyAwarePathExtension?.lowercased() ?? "Unknown"
            Text(verbatim: "Media Type: \(imageType) ")
            if let duration = controlState.duration {
                Text(verbatim: "Duration: \(String(format: "%.4fs", duration))")
                    .monospacedDigit()
            } else {
                Text(verbatim: "Duration: None")
            }
            Text(verbatim: "Playback Position: \(String(format: "%.4f", controlState.playbackPosition))")
                .monospacedDigit()
            if let target = controlState.scrubTarget {
                Text(verbatim: "Scrub Target: \(String(format: "%.4f", target))")
                    .monospacedDigit()
            } else {
                Text(verbatim: "Scrub Target: None")
            }
            Text(verbatim: "Scrub Rate: \(String(format: "%.4f", scrubRate))")
                .monospacedDigit()
        }
        .padding(Constants.main.standardSpacing)
        .contentShape(.rect)
        .font(.footnote)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: Constants.main.standardSpacing))
        .onTapGesture {
            withAnimation {
                devToolsShown = false
            }
        }
    }
    
    @ViewBuilder
    var playbackBar: some View {
        VStack(spacing: Constants.main.halfSpacing) {
            if let readouts = controlState.playbackReadouts {
                HStack {
                    Text(readouts.position)
                    Spacer()
                    Text(readouts.duration)
                }
                .font(.footnote)
                .fontWeight(.semibold)
                .shadow(radius: 2)
            }
            
            Color.clear.contentShape(.rect)
                .glassEffect()
                .frame(maxWidth: .infinity)
                .frame(height: 10)
                .overlay {
                    GeometryReader { geo in
                        let width = geo.size.width - 10 // prevent circle going past end of capsule
                        Circle()
                            .fill(.white)
                            .frame(width: 6, height: 6)
                            .padding(2)
                            .offset(x: (controlState.scrubTarget ?? controlState.playbackPosition) * width)
                            .onAppear {
                                // set playbackBarHitbox to be a bit thicker than the real hitbox
                                let realHitbox = geo.frame(in: .global)
                                playbackBarHitbox = .init(
                                    x: realHitbox.minX,
                                    y: realHitbox.maxY - 80,
                                    width: realHitbox.width,
                                    height: 100
                                )
                            }
                    }
                }
                .environment(\.colorScheme, .dark)
        }
        .padding(.horizontal, Constants.main.standardSpacing)
        .allowsHitTesting(false)
    }
    
    @ViewBuilder
    var playButton: some View {
        Button {
            controlState.animating.toggle()
        } label: {
            videoStateButtonLabel(
                isOn: controlState.animating,
                text: (on: "Pause", off: "Play"),
                icons: (on: .general.pause, off: .general.play))
        }
    }
    
    @ViewBuilder
    var saveButton: some View {
        Button("Save", icon: .general.import) {
            Task { await saveMedia(url: url) }
        }
    }
    
    @ViewBuilder
    var shareButton: some View {
        Button("Share", icon: .general.share) {
            Task { await shareImage(url: url, navigation: navigation) }
        }
    }
    
    @ViewBuilder
    var quickLookButton: some View {
        Button {
            Task { await showQuickLook(url: url) }
        } label: {
            Label("Quick Look", icon: .general.menu)
                .symbolVariant(.circle)
        }
    }
    
    @ViewBuilder
    var muteButton: some View {
        Button {
            controlState.muted.toggle()
        } label: {
            videoStateButtonLabel(
                isOn: controlState.muted,
                text: (on: "Mute", off: "Unmute"),
                icons: (on: .general.mute, off: .general.unmute))
        }
    }
    
    // MARK: Zoom and Scale
    
    @ViewBuilder
    var scaleDisplay: some View {
        Text(String(format: "%.1fx", scaleDisplayValue))
            .padding(Constants.main.standardSpacing)
            .padding(.horizontal, Constants.main.halfSpacing)
            .glassEffect()
            .environment(\.colorScheme, .dark)
            .padding(.leading, Constants.main.standardSpacing)
            .opacity(scaleDisplayShown ? 1 : 0)
    }
    
    @ViewBuilder
    func videoStateButtonLabel(
        isOn: Bool,
        text: (on: LocalizedStringResource, off: LocalizedStringResource),
        icons: (on: Icon, off: Icon)) -> some View {
        Label {
            Text(isOn ? text.on : text.off)
        } icon: {
            Image(icon: isOn ? icons.on : icons.off)
                .symbolVariant(.fill)
                .contentTransition(.symbolEffect(.replace, options: .speed(2)))
        }
    }
}
