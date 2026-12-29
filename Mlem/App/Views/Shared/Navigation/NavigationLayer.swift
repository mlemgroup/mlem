//
//  NavigationLayer.swift
//  Mlem
//
//  Created by Sjmarf on 28/04/2024.
//

import MlemMiddleware
import SwiftUI
import UniformTypeIdentifiers

@Observable
class NavigationLayer: Identifiable {
    var id: ObjectIdentifier { .init(self) }
    
    weak var model: NavigationModel?
    var detailLayer: NavigationLayer?
    weak var sidebarLayer: NavigationLayer?
    var index: Int
    
    var root: NavigationFrame
    var path: [NavigationFrame]
    var hasNavigationStack: Bool
    var isFullScreenCover: Bool
    var canDisplayToasts: Bool

    var rootViewPresentationDetent: PresentationDetent 

    var isDeselected: Bool = false

    // Used by ActionSheet
    var rootChangePending: Bool = false
    
    init(
        root: NavigationPage,
        path: [NavigationPage] = [],
        model: NavigationModel,
        index: Int = -1,
        hasNavigationStack: Bool = true,
        isFullScreenCover: Bool = false,
        canDisplayToasts: Bool = true
    ) {
        self.model = model
        self.index = index
        self.root = .init(page: root)
        self.path = path.map { .init(page: $0) }
        self.hasNavigationStack = hasNavigationStack
        self.isFullScreenCover = isFullScreenCover
        self.canDisplayToasts = canDisplayToasts
        self.rootViewPresentationDetent = root.presentationDetentConfiguration?.default.presentationDetent() ?? .large
    }
    
    @MainActor
    func push(_ page: NavigationPage) {
        if openInDetailLayer(page) || openInSidebarLayer(page) {
            return
        }
        if hasNavigationStack {
            // This prevents keyboard animation glitches when navigating whilst the keyboard is open
            UIApplication.shared.firstKeyWindow?.endEditing(true)
            path.append(.init(page: page))
        } else {
            openSheet(page)
        }
    }
    
    @MainActor
    private func openInDetailLayer(_ page: NavigationPage) -> Bool {
        guard let detailLayer, let detailPage = page.detailPage else { return false }
        detailLayer.isDeselected = false
        detailLayer.popToRoot()
        detailLayer.replace(detailPage)
        return true
    }

    @MainActor
    private func openInSidebarLayer(_ page: NavigationPage) -> Bool {
        guard let sidebarLayer, page.opensInSidebar else { return false }
        sidebarLayer.push(page)
        return true
    }

    @MainActor
    func clearDetailLayer() {
        detailLayer?.isDeselected = false
        detailLayer?.popToRoot()
        detailLayer?.replace(.noPostSelected)
    }

    func isShowingInDetailLayer(_ page: NavigationPage) -> Bool {
        guard case let .post(post, _, _, _) = page,
              detailLayer?.isDeselected == false,
              case let .post(selectedPost, _, _, _) = detailLayer?.topPostPage else { return false }
        return post.actorId == selectedPost.actorId
    }

    private var topPostPage: NavigationPage? {
        (path.reversed().map(\.page) + [root.page]).first {
            if case .post = $0 { true } else { false }
        }
    }

    /// Replaces the current top level page with the given NavigationPage. Useful for redirecting from interim
    /// pages that should not appear in navigation history.
    @MainActor
    func replace(_ page: NavigationPage) {
        if hasNavigationStack {
            // This prevents keyboard animation glitches when navigating whilst the keyboard is open
            UIApplication.shared.firstKeyWindow?.endEditing(true)
            if path.isEmpty {
                root.replacePage(with: page)
            } else {
                path[path.count - 1].replacePage(with: page)
            }
        } else {
            openSheet(page)
        }
    }

    @MainActor
    func pop() {
        if !path.isEmpty {
            path.removeLast()
        }
        if path.isEmpty, index != -1 {
            model?.closeSheets(aboveIndex: index)
        }
    }
    
    @MainActor
    func dismissSheet() {
        model?.closeSheets(aboveIndex: index)
    }
    
    var isTopSheet: Bool {
        isInsideSheet && index == (model?.layers.count ?? 0) - 1
    }
    
    var isBottomLayer: Bool { index == -1 }
    
    var isToastDisplayer: Bool {
        isInsideSheet
            && canDisplayToasts
            && model?.layers.last(where: { $0.canDisplayToasts }) === self
    }
    
    func popToRoot() {
        path.removeAll()
    }
    
    var isAtRoot: Bool { path.isEmpty }
    
    /// Open a new sheet, optionally with navigation enabled. If `nil` is specified for `hasNavigationStack`, the value of `page.hasNavigationStack` will be used.
    @MainActor
    func openSheet(_ page: NavigationPage, hasNavigationStack: Bool? = nil) {
        guard let model else {
            assertionFailure()
            return
        }
        rootChangePending = true
        if case .actionSheet = root.page {
            withAnimation {
                if let detentsConfiguration = page.presentationDetentConfiguration {
                    if detentsConfiguration.detents.contains(.large), self.rootViewPresentationDetent != .large {
                        rootViewPresentationDetent = .large
                    } else if detentsConfiguration.detents.contains(.medium), self.rootViewPresentationDetent != .medium {
                        rootViewPresentationDetent = .medium
                    }
                } else {
                    rootViewPresentationDetent = .large
                }
            } completion: {
                withAnimation(.easeOut(duration: 0.3)) {
                    self.root = .init(page: page)
                    self.hasNavigationStack = page.hasNavigationStack
                }
            }
        } else {
            model.openSheet(
                page,
                hasNavigationStack: hasNavigationStack ?? page.hasNavigationStack
            )
        }
    }
    
    /// Convenience proxy for showFullScreenCover. Opens the image viewer with the given URL and disables animations on the fullScreenCover.
    @MainActor
    func showImageViewer(url: URL) {
        withoutAnimation {
            self.showFullScreenCover(.imageViewer(url), hasNavigationStack: false)
        }
    }
    
    /// Open a new sheet, optionally with navigation enabled. If `nil` is specified for `hasNavigationStack`, the value of `page.hasNavigationStack` will be used.
    @MainActor
    func showFullScreenCover(_ page: NavigationPage, hasNavigationStack: Bool? = nil) {
        model?.showFullScreenCover(
            page,
            hasNavigationStack: hasNavigationStack ?? page.hasNavigationStack
        )
    }
    
    @MainActor
    func showPhotosPicker(for imageUploadManager: ImageUploadManager, api: ApiClient) async throws {
        guard let model else { return }
        let photo = await withCheckedContinuation { continuation in
            model.contentPickerTracker.photosPickerCallback = { continuation.resume(returning: $0) }
        }
        guard let photo else { return }
        try await imageUploadManager.choosePhoto(photo)
    }
    
    @MainActor
    func showFilePicker(for imageUploadManager: ImageUploadManager, api: ApiClient) async throws {
        guard let model else { return }
        let url = await withCheckedContinuation { continuation in
            model.contentPickerTracker.showingFilePicker = true
            model.contentPickerTracker.filePickerContentTypes = [.image]
            model.contentPickerTracker.filePickerCallback = { continuation.resume(returning: $0) }
        }
        guard let url else { return }
        try await imageUploadManager.chooseFile(localUrl: url)
    }

    @MainActor
    func showFilePicker(types: [UTType], callback: @escaping (Data) async -> Void) {
        model?.contentPickerTracker.showingFilePicker = true
        model?.contentPickerTracker.filePickerContentTypes = types
        model?.contentPickerTracker.filePickerCallback = { url in
            guard let url else { return }
            Task {
                do {
                    guard url.startAccessingSecurityScopedResource() else {
                        throw MlemError.cannotAccessSecurityScopedResource
                    }
                    let data = try Data(contentsOf: url)
                    await callback(data)
                    url.stopAccessingSecurityScopedResource()
                } catch {
                    url.stopAccessingSecurityScopedResource()
                    handleError(error)
                }
            }
        }
    }
    
    @MainActor
    @discardableResult
    func triggerUpload(
        for imageUploadManager: ImageUploadManager,
        api: ApiClient
    ) async throws -> UploadConfirmationView.Outcome {
        if Settings.get(\.behavior_confirmImageUploads) {
            let outcome = await withCheckedContinuation { continuation in
                openSheet(.confirmUpload(
                    imageManager: imageUploadManager,
                    uploadApi: api,
                    callback: { continuation.resume(returning: $0) }
                ))
            }
            if outcome == .cancelled {
                imageUploadManager.clear()
            }
            return outcome
        } else {
            try await imageUploadManager.upload(api: api)
            return .uploaded
        }
    }

    @MainActor
    func dismissingActionSheet(_ callback: @escaping () -> Void) {
        if case .actionSheet = root.page {
            dismissSheet()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                callback()
            }
        } else {
            callback()
        }
    }
    
    var isInsideSheet: Bool { index != -1 }
    
    // Can be used inside of an `.onDisappear` to determine whether the disappearance was caused by the sheet closing
    var isAlive: Bool { model != nil }
    
    var isImageViewer: Bool {
        switch root.page {
        case .imageViewer: true
        default: false
        }
    }
}

private extension NavigationPage {
    var detailPage: NavigationPage? {
        switch self {
        case let .post(post, scrollTargetedComment, communityContext, _):
            .post(post, scrollTargetedComment: scrollTargetedComment, communityContext: communityContext)
        case let .postStub(stub, _):
            .postStub(stub)
        default:
            nil
        }
    }

    var opensInSidebar: Bool {
        switch self {
        case .community, .communityStub:
            true
        default:
            false
        }
    }
}
