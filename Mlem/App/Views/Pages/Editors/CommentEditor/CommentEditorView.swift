//
//  CommentEditorView.swift
//  Mlem
//
//  Created by Sjmarf on 14/07/2024.
//

import ComponentViews
import Haptics
import LemmyMarkdownUI
import MlemMiddleware
import os
import SwiftUI
import Theming
import Dependencies
import Combine

// swiftlint:disable file_length

// swiftlint:disable:next type_body_length
struct CommentEditorView: View {
    private let log: Logger = .mlemLogger()
    
    @Environment(AppState.self) var appState
    @Environment(HapticManager.self) var hapticManager
    @Environment(NavigationLayer.self) var navigation
    @Environment(DraftsTracker.self) var draftsTracker
    @Environment(\.dismiss) var dismiss
    
    @Setting(\.person_showAvatar) private var showPersonAvatar
    @Setting(\.community_showAvatar) private var showCommunityAvatar
    @Setting(\.dev_developerMode) private var developerMode
    
    enum ResolutionState: Equatable {
        case success, notFound, error(ErrorDetails), resolving
    }
    
    @State var textView: UITextView = .init()

    let commentTreeTracker: CommentTreeTracker?
    
    @State var commentToEdit: Comment?
    @State var originalContext: Context?
    @State var resolvedContext: Context?
    @State var resolutionState: ResolutionState = .success
    @State var sending: Bool = false

    @State var account: UserAccount
    @State var presentationSelection: PresentationDetent = .large
    @State var language: Locale.Language?
    
    @State var textIsEmpty: Bool = true
    @State var markdownToolbarEditorModel: MarkdownEditorToolbarModel = .init()
    @State var uploadHistory: ImageUploadHistoryManager = .init()
    @State var slurMatch: String?
    @State var slurTask: Task<Void, Never>?

    @State var slurRegex: Regex<AnyRegexOutput>?
    
    var accountsTracker: AccountsTracker { .main }
    @State var draft: CommentDraft?
    @State var availableDrafts: [CommentDraft]?
    @State var draftSaved: Date?
    @State var task: Task<Void, Never>?
    
    /// Creates a CommentEditorView with a specified draft
    init(
        draftAuthor: UserAccount,
        draft: CommentDraft,
        context: Context,
        commentTreeTracker: CommentTreeTracker? = nil
    ) {
        // author is required for this initializer to enforce only using this initializer with a resolved draft
        self._originalContext = .init(wrappedValue: context)
        self._resolvedContext = .init(wrappedValue: context)
        self.commentTreeTracker = commentTreeTracker
        self._account = .init(wrappedValue: draftAuthor)
        self._slurRegex = .init(wrappedValue: draftAuthor.api.myInstance?.slurRegex())
        self._draft = .init(wrappedValue: draft)
        self._language = .init(wrappedValue: draft.language)
        self._draftSaved = .init(wrappedValue: draft.touched)
        self._textIsEmpty = .init(wrappedValue: draft.text.isEmpty)
        textView.text = draft.text
    }
    
    /// Creates a generics CommentEditorView. If drafts are available for the context, the most recently touched
    /// draft will be automatically selected
    init?(
        commentToEdit: Comment? = nil,
        context: Context? = nil,
        commentTreeTracker: CommentTreeTracker? = nil
    ) {
        self.commentToEdit = commentToEdit
        self._originalContext = .init(wrappedValue: context)
        self._resolvedContext = .init(wrappedValue: context)
        self.commentTreeTracker = commentTreeTracker
        let userAccount = AppState.main.firstAccount as? UserAccount
        if let userAccount {
            self._account = .init(wrappedValue: userAccount)
        } else {
            return nil
        }
        self._slurRegex = .init(wrappedValue: AppState.main.firstApi.myInstance?.slurRegex())

        if let commentToEdit {
            textView.text = commentToEdit.content.string
        } else {
            if let context,
               let userAccount,
               let lastDraft = DraftsTracker.main.getMostRecentDraft(
                target: context.actorId,
                author: userAccount.actorId) {
                self._draft = .init(wrappedValue: lastDraft)
                self._language = .init(wrappedValue: lastDraft.language)
                self._draftSaved = .init(wrappedValue: lastDraft.touched)
                self._textIsEmpty = .init(wrappedValue: lastDraft.text.isEmpty)
                textView.text = lastDraft.text
            } else {
                textView.text = ""
            }
        }
    }
        
    var minTextEditorHeight: CGFloat {
        UIFont.preferredFont(forTextStyle: .body).lineHeight * 4 + 15
    }

    var body: some View {
        CollapsibleSheetView(presentationSelection: $presentationSelection, canDismiss: textIsEmpty) {
            NavigationStack {
                content
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            if !textIsEmpty {
                                Menu("Close", icon: .general.close) {
                                    Section {
                                        Button(
                                            availableDrafts?.isEmpty ?? false ? "Save Draft" : "Save Current Draft",
                                            icon: .general.import) {
                                            Task {
                                                await saveDraft()
                                            }
                                            dismiss()
                                        }
                                    }
                                    Section {
                                        Button(
                                            availableDrafts?.isEmpty ?? false ? "Delete Draft" : "Delete Current Draft",
                                            icon: .general.delete, role: .destructive) {
                                            deleteCurrentDraft()
                                            dismiss()
                                        }
                                        
                                        if !(availableDrafts?.isEmpty ?? true) {
                                            Button("Delete All Drafts", icon: .general.delete, role: .destructive) {
                                                deleteAllDrafts()
                                                dismiss()
                                            }
                                        }
                                    }
                                }
                            } else {
                                CloseButtonView()
                            }
                        }
                        ToolbarItem(placement: .principal) {
                            if AccountsTracker.main.userAccounts.count > 1, commentToEdit == nil {
                                AccountPickerMenu(account: $account) {
                                    HStack(spacing: 3) {
                                        FullyQualifiedLabelView(account, labelStyle: .medium, showAvatar: false)
                                        Image(icon: .general.dropDown)
                                            .symbolVariant(.circle.fill)
                                            .symbolRenderingMode(.hierarchical)
                                            .tint(.themedSecondary)
                                            .imageScale(.small)
                                            .fontWeight(.bold)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            if sending {
                                ProgressView()
                            } else {
                                sendButton
                            }
                        }
                    }
                    .background(.themedGroupedBackground)
            }
            .presentationBackground(.themedGroupedBackground)
            .task(id: account) { await resolveContext() }
        }
        .onDisappear {
            // If we didn't have the `isAlive` check here, the images would
            // get deleted when you click on a link in the reply context
            if !navigation.isAlive, !sending, !uploadHistory.uploads.isEmpty {
                log.debug("Deleting uploaded images...")
                uploadHistory.deleteAll()
            }
        }
        .onChange(of: presentationSelection) {
            if presentationSelection == .large {
                textView.becomeFirstResponder()
            }
        }
        .onChange(of: navigation.isTopSheet) {
            if navigation.isTopSheet, navigation.model != nil {
                textView.becomeFirstResponder()
            }
        }
        .onChange(of: account) {
            handleAccountChange()
        }
        .onAppear {
            loadAvailableDrafts()
        }
    }
    
    @ViewBuilder
    var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Constants.main.standardSpacing) {
                if resolutionState == .notFound {
                    resolutionWarning
                        .padding(.horizontal, 10)
                }
                
                VStack(spacing: Constants.main.standardSpacing) {
                    MarkdownTextEditor(
                        onChange: {
                            if $0.isEmpty != textIsEmpty {
                                textIsEmpty = $0.isEmpty
                            }
                            checkSlurFilter(text: $0)
                            debouncedSaveDraft()
                        },
                        prompt: "Start writing...",
                        textView: textView,
                        content: {
                            MarkdownEditorToolbarView(
                                textView: textView,
                                uploadHistory: uploadHistory,
                                model: markdownToolbarEditorModel
                            )
                        }
                    )
                    .onChange(of: account.api, initial: true) {
                        markdownToolbarEditorModel.imageUploadApi = account.api
                    }
                    .frame(
                        maxWidth: .infinity,
                        minHeight: minTextEditorHeight,
                        maxHeight: .infinity,
                        alignment: .topLeading
                    )

                    HStack {
                        Spacer()
                        if let ids = account.api.myPerson?.discussionLanguageIds.value, ids.count > 1 {
                            LanguagePickerView(api: account.api, selected: $language)
                        }
                        
                        Button {
                            newDraft()
                        } label: {
                            Label("New Draft", icon: .general.createDraft)
                                .labelStyle(.embeddedEditor(color: textIsEmpty ? .themedSecondary : .themedAccent))
                        }
                        .disabled(textIsEmpty)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Constants.main.standardSpacing)

                    if let slurMatch {
                        FilterViolationWarning(failures: [account.host: slurMatch])
                            .padding(.horizontal, Constants.main.standardSpacing)
                    }
                }
                .padding(.vertical, Constants.main.standardSpacing)
                .background(.themedSecondaryGroupedBackground, in: .rect(cornerRadius: Constants.main.standardSpacing))
                .paletteBorder(cornerRadius: Constants.main.standardSpacing)
                .padding(.horizontal, Constants.main.standardSpacing)
                
                if developerMode, let draft {
                    Text(verbatim: draft.draftId.uuidString)
                        .font(.footnote)
                        .foregroundStyle(.themedSecondary)
                        .padding(.horizontal, Constants.main.standardSpacing)
                }
                
                draftPicker
                    .padding(Constants.main.standardSpacing)
                    .background(.themedSecondaryGroupedBackground, in: .rect(cornerRadius: Constants.main.standardSpacing))
                    .paletteBorder(cornerRadius: Constants.main.standardSpacing)
                    .padding(.horizontal, Constants.main.standardSpacing)
                
                contextView
                    .padding(Constants.main.standardSpacing)
                    .background(.themedSecondaryGroupedBackground, in: .rect(cornerRadius: Constants.main.standardSpacing))
                    .paletteBorder(cornerRadius: Constants.main.standardSpacing)
                    .padding(.horizontal, Constants.main.standardSpacing)
            }
            .animation(.easeOut(duration: 0.2), value: resolutionState == .notFound)
            .padding(.bottom, Constants.main.standardSpacing)
        }
        .scrollBounceBehavior(.basedOnSize)
        .markdownToolbarKeyboardInset([textView])
        .task { await inferContextFromCommentToEdit() }
    }
    
    @ViewBuilder
    var contextView: some View {
        switch originalContext {
        case let .post(post):
            VStack(alignment: .leading, spacing: Constants.main.standardSpacing) {
                HStack {
                    ExpectedView(post.community) { community in
                        FullyQualifiedLinkView(
                            community,
                            labelStyle: .medium,
                            blurred: post.nsfw
                        )
                    } placeholder: {
                        Text(verbatim: .communityPlaceholder).redacted(reason: .placeholder)
                    }
                    Spacer()
                    selectTextButton
                }
                LargePostBodyView(post: post, isPostPage: true, shouldBlur: post.nsfw)
                ExpectedView(post.creator) { creator in
                    FullyQualifiedLinkView(
                        creator,
                        labelStyle: .medium,
                        blurred: post.nsfw)
                } placeholder: {
                    Text(verbatim: .personPlaceholder).redacted(reason: .placeholder)
                }
            }
        case let .comment(comment):
            VStack(alignment: .leading, spacing: Constants.main.standardSpacing) {
                HStack {
                    ExpectedView(comment.creator) { creator in
                        FullyQualifiedLinkView(
                            creator,
                            labelStyle: .small
                        )
                    } placeholder: {
                        Text(verbatim: .personPlaceholder).redacted(reason: .placeholder)
                    }
                    Spacer()
                    selectTextButton
                }
                CommentBodyView(comment: comment)
            }
        case nil:
            ProgressView()
        }
    }
    
    @ViewBuilder
    var selectTextButton: some View {
        Button("Select Text", icon: .general.select) {
            Task { @MainActor in
                textView.resignFirstResponder()
            }
            if let content = originalContext?.item.selectableContent {
                navigation.openSheet(.selectText(content))
            }
        }
        .labelStyle(.iconOnly)
    }
    
    @ViewBuilder
    var resolutionWarning: some View {
        Text("Failed to resolve post. Try another account.")
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity)
            .background(.opacity(0.2), in: .capsule)
            .foregroundStyle(.themedCaution)
    }
    
    @ViewBuilder
    var sendButton: some View {
        Button("Send", icon: commentToEdit != nil ? .general.success : .lemmy.send) {
            sending = true
            Task(priority: .userInitiated) {
                await send()
            }
        }
        .disabled(resolutionState != .success || textIsEmpty || slurMatch != nil)
        .buttonStyle(.glassProminent)
    }
    
    @ViewBuilder
    var draftPicker: some View {
        if let availableDrafts, !availableDrafts.isEmpty {
            DisclosureGroup("^[\(availableDrafts.count) Draft](inflect: true)") {
                VStack {
                    ForEach(availableDrafts, id: \.draftId) { draft in
                        CommentDraftRowView(draft: draft, inline: true) {
                            self.availableDrafts?.removeAll { $0.draftId == draft.draftId }
                            if draft.draftId == self.draft?.draftId {
                                self.draft = nil
                            }
                        }
                        .contentShape(.rect)
                        .onTapGesture {
                            Task {
                                await saveDraft()
                                loadDraft(draft)
                            }
                        }
                        .padding(.vertical, Constants.main.compactSpacing)
                        
                        if draft.draftId != availableDrafts.last?.draftId {
                            Divider()
                        }
                    }
                }
                .padding(.top, Constants.main.standardSpacing)
            }
        }
    }
}

// swiftlint:enable file_length
