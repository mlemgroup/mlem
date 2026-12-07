//
//  ImageViewer+Views.swift
//  Mlem
//
//  Created by Eric Andrews on 2025-01-18.
//

import SwiftUI
import Icons

extension ImageViewer {
    @ViewBuilder
    var content: some View {
        VStack {
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: EdgeInsets.self) { proxy in
            proxy.safeAreaInsets
        } action: { newValue in
            barTopInset = newValue.top
            barBottomInset = newValue.bottom
        }
        .overlay(alignment: .topTrailing) {
            if developerMode, devToolsShown {
                devToolsPanel
                    .padding(.horizontal, Constants.main.standardSpacing)
            }
        }
        .overlay(alignment: .bottom) {
            if controlState.animationAvailable {
                playbackBar
                    .padding(.bottom, playbackBarBottomPadding)
            }
        }
    }
    
    @ViewBuilder
    var media: some View {
        ZoomableImageView(
            url: url,
            controlState: controlState,
            scale: $zoomScale,
            offset: $zoomOffset,
            customDragMoved: dragMoved,
            customDragEnded: dragEnded
        ) {
            if enableControlTap, !mediaFailed, (showControls != .never) || controlState.animationAvailable {
                if controlsShown {
                    hideControls()
                } else {
                    revealControls()
                }
            }
        }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { newValue in
            mediaFrame = newValue
            viewerSize = newValue.size
        }
        .offset(y: offset)
        .ignoresSafeArea()
        .onChange(of: mediaFailed) {
            if mediaFailed {
                revealControls()
            }
        }
    }
    
    var playbackBarBottomPadding: CGFloat {
        guard toolbarVerticalEdge == nil else { return Constants.main.standardSpacing }
        let barOverhang = deviceBottomInset + Constants.main.barIconHitbox - barBottomInset
        return Constants.main.standardSpacing + max(barOverhang, 0)
    }
    
    var mediaFailed: Bool {
        controlState.loading == .failed || controlState.loading == .proxyFailed
    }
    
    func showQuickLook(url: URL) async {
        if let fileUrl = await downloadImageToFileSystem(url: url) {
            quickLookUrl = fileUrl
        }
    }
    
    // MARK: Toolbar
    
    var barsShown: Bool { controlsShown && !barsHiddenForDrag }
    
    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        if toolbarVerticalEdge == nil {
            developerToolsItem(placement: .topBarTrailing)
            closeItem(placement: .topBarTrailing)
            playbackItems
        } else {
            closeItem(placement: .topBarTrailing)
            developerToolsItem(placement: .topBarTrailing)
            actionItems(placement: .topBarTrailing)
            playbackItems
        }
    }
    
    @ToolbarContentBuilder
    var playbackItems: some ToolbarContent {
        if controlState.animationAvailable {
            ToolbarItem(placement: .bottomBar) {
                playButton
            }
        }
        
        if toolbarVerticalEdge == nil {
            ToolbarSpacer(.flexible, placement: .bottomBar)
            
            ToolbarItemGroup(placement: .bottomBar) {
                saveButton
                shareButton
                quickLookButton
            }
            
            ToolbarSpacer(.flexible, placement: .bottomBar)
        }
        
        if controlState.audioAvailable {
            ToolbarItem(placement: .bottomBar) {
                muteButton
            }
        } else if controlState.animationAvailable, toolbarVerticalEdge == nil {
            ToolbarItem(placement: .bottomBar) {
                muteButton
                    .hidden()
                    .accessibilityHidden(true)
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
    
    @ToolbarContentBuilder
    func closeItem(placement: ToolbarItemPlacement) -> some ToolbarContent {
        if showCloseButton {
            ToolbarItem(placement: placement) {
                Button(role: .close) {
                    fadeDismiss()
                }
            }
        }
    }
    
    @ToolbarContentBuilder
    func developerToolsItem(placement: ToolbarItemPlacement) -> some ToolbarContent {
        if developerMode {
            ToolbarItem(placement: placement) {
                Button("Toggle Developer Tools", icon: .settings.developerMode) {
                    withAnimation {
                        devToolsShown.toggle()
                    }
                }
            }
        }
    }
    
    @ToolbarContentBuilder
    func actionItems(placement: ToolbarItemPlacement) -> some ToolbarContent {
        ToolbarItem(placement: placement) {
            saveButton
        }
        
        ToolbarItem(placement: placement) {
            shareButton
        }
        
        ToolbarItem(placement: placement) {
            quickLookButton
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
    
    /// Hitbox of the playback bar in the media's coordinate space, a bit thicker than the real bar
    var playbackBarHitbox: CGRect? {
        guard let playbackBarFrame else { return nil }
        return .init(
            x: playbackBarFrame.minX - mediaFrame.minX,
            y: playbackBarFrame.maxY - mediaFrame.minY - 80,
            width: playbackBarFrame.width,
            height: 100
        )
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
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .global)
                } action: { newValue in
                    playbackBarFrame = newValue
                }
                .overlay {
                    GeometryReader { geo in
                        let width = geo.size.width - 10 // prevent circle going past end of capsule
                        Circle()
                            .fill(.white)
                            .frame(width: 6, height: 6)
                            .padding(2)
                            .offset(x: (controlState.scrubTarget ?? controlState.playbackPosition) * width)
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
    
    var scaleDisplayTopPadding: CGFloat {
        guard toolbarVerticalEdge == nil else { return barTopInset }
        return max(barTopInset - Constants.main.toolbarButtonSize - Constants.main.standardSpacing, 0)
    }
    
    @ViewBuilder
    var scaleDisplay: some View {
        Text(String(format: "%.1fx", scaleDisplayValue))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, Constants.main.standardSpacing + Constants.main.halfSpacing)
            .frame(minHeight: Constants.main.toolbarButtonSize)
            .glassEffect()
            .environment(\.colorScheme, .dark)
            .padding(.horizontal)
            .padding(.top, scaleDisplayTopPadding)
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: toolbarVerticalEdge == .leading ? .topTrailing : .topLeading
            )
            .ignoresSafeArea(edges: .top)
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
