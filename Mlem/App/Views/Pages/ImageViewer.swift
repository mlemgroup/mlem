//
//  ImageViewer.swift
//  Mlem
//
//  Created by Sjmarf on 13/06/2024.
//

import SwiftUI
import Media

struct ImageViewer: View {
    @Environment(NavigationLayer.self) var navigation
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @Setting(\.dev_developerMode) var developerMode
    @Setting(\.a11y_zoomSliderLocation) var zoomSliderLocation
    @Environment(\.toolbarVerticalEdge_) var toolbarVerticalEdge
    
    let url: URL
    
    let duration: CGFloat = 0.25
    @State var viewerSize: CGSize = .zero
    
    @State var controlState: MediaControlState

    @Setting(\.imageViewer_showControls) var showControls
    @Setting(\.imageViewer_showCloseButton) var showCloseButton
    @Setting(\.imageViewer_showZoomIndicator) var showZoomIndicator
    @Setting(\.imageViewer_dismissThreshold) var dismissThreshold
    
    /// Current scale of the zoomable image
    @State var zoomScale: CGFloat = 1.0
    
    /// Offset of the zoomable image
    @State var zoomOffset: CGSize = .zero
    
    /// True when the scale indicator should be visible, false otherwise
    @State var scaleDisplayShown: Bool = false
    
    /// True when the current drag gesture is a scrub, false when dismiss, nil when no gesture
    @State var dragIsScrub: Bool?
    
    /// controlState.playbackPosition when current scrub segment began
    @State var scrubStartedPlaybackPosition: CGFloat?
    
    /// controlState.playbackPosition when current scrub segment began
    @State var scrubSegmentOffset: CGFloat = 0
    
    /// Current scrubbing rate
    @State var scrubRate: CGFloat = 1
    
    @State var playbackBarFrame: CGRect?
    
    @State var mediaFrame: CGRect = .zero
    
    /// True when the image is zoomed in, false otherwise
    @State var isZoomed: Bool = false
    
    /// True when dimissal is in progress, false otherwise
    @State var isDismissing: Bool = false
    
    @State var barsHiddenForDrag: Bool = false
    
    @State var barBottomInset: CGFloat = 0
    @State var deviceBottomInset: CGFloat = 0
    
    /// Vertical offset of the viewer
    @State var offset: CGFloat = 0
    
    /// Opacity of the viewer
    @State var opacity: CGFloat = 0
    
    /// When true, enables tapping to show/hide controls
    @State var enableControlTap: Bool = true
    
    @State var quickLookUrl: URL?
    
    /// Value to show in the top leading scale display (either scrub rate or zoom depending)
    @State var scaleDisplayValue: CGFloat = 1
    
    @State var devToolsShown: Bool = false
    
    /// Whether the controls are currently visible
    @State var controlsShown: Bool
    
    init(url: URL, mediaTracker: MediaTracker) {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        components.queryItems = components.queryItems?.filter { $0.name != "thumbnail" }
        self.controlsShown = Settings.get(\.imageViewer_showControls) == .immediately
        let url = components.url!
        
        self.url = url
        self.controlState = mediaTracker.controlState(for: url) {
            .init(
                url: url,
                blurred: false,
                animating: true,
                muted: Settings.get(\.behavior_muteVideos),
                scrubbingAvailable: true
            )
        }
    }
    
    var body: some View {
        NavigationStack {
            content
                .toolbar { toolbarContent }
                .containerBackground(.clear, for: .navigation)
        }
        .blur(radius: barsShown ? 0 : 6)
        .opacity(barsShown ? 1 : 0)
        .allowsHitTesting(barsShown)
        .background { media }
        .overlay(alignment: .topLeading) {
            if showZoomIndicator {
                scaleDisplay
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.safeAreaInsets.bottom
        } action: { newValue in
            deviceBottomInset = newValue
        }
        .environment(\.colorScheme, .dark)
        .opacity(opacity)
        .onChange(of: isZoomed) {
            if isZoomed {
                hideControls()
            } else if showControls == .immediately {
                revealControls()
            }
        }
        .onAppear {
            controlState.animating = true
            animateOpacityUpdate(1.0)
        }
        .onChange(of: scrubRate) {
            if dragIsScrub ?? false { // don't update value if not currently scrubbing
                scaleDisplayValue = scrubRate
            }
        }
        .onChange(of: zoomScale) {
            scaleDisplayValue = zoomScale
            isZoomed = zoomScale != 1.0
        }
        .onChange(of: scaleDisplayValue) {
            if !scaleDisplayShown {
                withAnimation(.easeIn(duration: 0.1)) {
                    scaleDisplayShown = true
                }
            }
            let oldScale: CGFloat = scaleDisplayValue
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if scaleDisplayValue == oldScale {
                    withAnimation {
                        scaleDisplayShown = false
                    }
                }
            }
        }
        .quickLookPreview($quickLookUrl)
        .presentationBackground(.clear)
        .statusBarHidden(!isDismissing)
    }
    
    func dragMoved(value: BridgeDragValue) {
        guard !isZoomed else {
            return
        }
        
        let dragIsScrub = dragIsScrub ?? (abs(value.velocity.height) < abs(value.velocity.width))
        self.dragIsScrub = dragIsScrub
        
        if dragIsScrub {
            if controlState.animationAvailable, controlState.enableAnimation {
                handleScrubUpdate(value)
            }
        } else if !isDismissing {
            if barsHiddenForDrag {
                handleOffsetUpdate(value.translation.height)
            } else {
                withAnimation(.easeOut(duration: duration)) {
                    barsHiddenForDrag = true
                    handleOffsetUpdate(value.translation.height)
                }
            }
        }
    }
    
    func dragEnded() {
        guard let scrubbing = dragIsScrub else {
            assertionFailure("dragGesture ended but dragIsScrub not defined")
            return
        }
        dragIsScrub = nil
        
        if scrubbing {
            // scrub ended: reset scrubbing and re-enable control tap
            scrubRate = 1
            scrubStartedPlaybackPosition = nil
            scrubSegmentOffset = 0
            controlState.scrubTarget = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                enableControlTap = true
            }
        } else {
            // dismiss swipe ended: choose whether to dismiss or reset
            if abs(offset) > CGFloat(dismissThreshold) * 10 {
                swipeDismiss(finalOffset: offset > 0 ? viewerSize.height : -viewerSize.height)
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    enableControlTap = true
                }
                animateOffsetUpdate(0)
                withAnimation(.easeIn(duration: duration)) {
                    barsHiddenForDrag = false
                }
            }
        }
    }
    
    func fadeDismiss() {
        animateOpacityUpdate(0) {
            withoutAnimation {
                isDismissing = true
                dismiss()
            }
        }
    }
    
    private func swipeDismiss(finalOffset: CGFloat) {
        isDismissing = true
        animateOffsetUpdate(finalOffset) {
            withoutAnimation {
                dismiss()
            }
        }
    }
    
    func hideControls() {
        withAnimation(.easeOut(duration: duration)) {
            controlsShown = false
        }
    }
    
    /// Returns controls to a visible state
    func revealControls() {
        guard !controlsShown else { return }
        
        withAnimation(.easeIn(duration: duration)) {
            controlsShown = true
        }
    }
    
    private func animateOpacityUpdate(_ newOpacity: CGFloat, callback: (() -> Void)? = nil) {
        withAnimation(.easeOut(duration: duration)) {
            opacity = newOpacity
        }
        if let callback {
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                callback()
            }
        }
    }
    
    /// Sets the offsets to the given value with animation. If a callback is given, calls it when the animation completes.
    /// - Parameters:
    ///   - newOffset: value to update offsets to
    ///   - callback: function to call when animation completes
    private func animateOffsetUpdate(_ newOffset: CGFloat, callback: (() -> Void)? = nil) {
        withAnimation(.easeOut(duration: duration)) {
            handleOffsetUpdate(newOffset)
        }
        if let callback {
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                callback()
            }
        }
    }
    
    /// Updates offset and opacity to match the given raw offset
    /// - Parameter newOffset: raw offset to update for
    private func handleOffsetUpdate(_ newOffset: CGFloat) {
        offset = newOffset
        opacity = 1.0 - (abs(newOffset) / viewerSize.height)
    }
    
    /// Responds to scrub updates
    /// - Parameter value: latest scrub gesture value
    private func handleScrubUpdate(_ value: BridgeDragValue) {
        revealControls()
        
        let playbackBarHitbox = playbackBarHitbox
        let onPlaybackBar: Bool = playbackBarHitbox?.contains(value.startLocation) ?? false
        
        // Track playback position when current scrub segment started to offset from.
        // If the scrub started on playback bar, we want to snap to the start location, so we set scrubStartedPlaybackPosition
        // to the value corresponding to the scrub start position
        if scrubStartedPlaybackPosition == nil {
            if onPlaybackBar, let playbackBarHitbox {
                let barPosition = (value.startLocation.x - playbackBarHitbox.minX) / playbackBarHitbox.width
                scrubStartedPlaybackPosition = barPosition.bounded(lower: 0, upper: 1)
            } else {
                scrubStartedPlaybackPosition = controlState.playbackPosition
            }
        }
        
        // disable variable scrub rate if scrubbing playback bar
        if !onPlaybackBar {
            // scrub rate is controlled by the height of the scrub gesture.
            // Every 50px increases/decreases scrub rate by 2x to a max of 8x; update in increments of 10px
            let heightStep: CGFloat = value.translation.height.stepped(by: 10) / 50
            let newScrubRate: CGFloat = (1 / pow(2, heightStep)).bounded(lower: 0.125, upper: 8)
            if newScrubRate != scrubRate {
                // when the scrub rate changes, compute future scrub targets as if the translation started at the current point and scrubTarget
                scrubStartedPlaybackPosition = controlState.scrubTarget ?? controlState.playbackPosition
                scrubSegmentOffset = value.translation.width
                scrubRate = newScrubRate
            }
        }
        
        guard let scrubStartedPlaybackPosition else {
            assertionFailure("drag is scrub but scrubStartedPlaybackPosition is nil")
            return
        }
        
        // compute x translation since scrub segment began and adjust by scrub rate
        let scrubSegmentTranslation = (value.translation.width - scrubSegmentOffset) * scrubRate
        // convert translation to a percentage of scrub area
        let scrubAreaWidth = onPlaybackBar ? playbackBarHitbox?.width ?? viewerSize.width : viewerSize.width
        let scrubTargetDelta = scrubSegmentTranslation / scrubAreaWidth
        let newScrubTarget = (scrubStartedPlaybackPosition + scrubTargetDelta).bounded(lower: 0, upper: 1)
        controlState.scrubTarget = newScrubTarget
    }
    
    func showQuickLook(url: URL) async {
        if let fileUrl = await downloadImageToFileSystem(url: url) {
            quickLookUrl = fileUrl
        }
    }
}

struct ImageViewerPage: View {
    @Environment(MediaTracker.self) var mediaTracker
    
    let url: URL
    
    var body: some View {
        ImageViewer(url: url, mediaTracker: mediaTracker)
    }
}
