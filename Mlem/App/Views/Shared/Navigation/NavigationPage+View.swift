//
//  NavigationPage+View.swift
//  Mlem
//
//  Created by Sjmarf on 28/04/2024.
//

import ComponentViews
import Icons
import MlemBackend
import MlemMiddleware
import SwiftUI

extension NavigationPage {
    @MainActor @ViewBuilder
    func sheetView(selectedDetent: Binding<PresentationDetent>) -> some View {
        if let presentationDetentConfiguration {
            view()
                .presentationDetents(configuration: presentationDetentConfiguration, selection: selectedDetent)
        } else {
            view()
        }
    }

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    @MainActor @ViewBuilder func view() -> some View {
        switch self {
        case .subscriptionList:
            SubscriptionListView()
        case .noPostSelected:
            ContentUnavailableView("No Post Selected", icon: .lemmy.post)
                .background(.themedBackground)
        case let .selectText(string):
            SelectTextView(text: string)
        case let .shareInstancePicker(sharable):
            ShareInstancePickerView(entity: sharable)
        case let .settings(page):
            page.view()
        case let .logIn(page):
            page.view()
        case let .signUp(instance):
            SignUpView(instance: instance)
        case .onboarding:
            OnboardingView()
        case let .feeds(listingType):
            FeedsView(listingType: listingType)
        case .savedFeed:
            VisitAgainView(filter: .saved)
        case .upvotedFeed:
            VisitAgainView(filter: .upvoted)
        case .topCommunities:
            TopCommunitiesListView()
        case .topPeople:
            TopPeopleListView()
        case .topInstances:
            TopInstancesListView()
        case let .communityStub(community):
            CommunityStubResolutionPage(stub: community)
        case let .community(community, visitContext):
            CommunityView(community: community, visitContext: visitContext)
        case .profile:
            ProfileView()
        case .inbox:
            InboxView()
        case .search:
            SearchView()
        case let .externalApiInfo(api: api, actorId: actorId):
            ExternalApiInfoView(api: api, actorId: actorId)
        case let .imageViewer(url):
            ImageViewerPage(url: url)
        case .quickSwitcher:
            QuickSwitcherView()
        case let .report(target, community):
            ReportEditorView(target: target, community: community)
        case let .remove(target):
            ContentRemovalEditorView(target: target)
        case let .purge(target):
            ContentPurgeEditorView(target: target)
        case let .ban(person, isBannedFromCommunity: isBannedFromCommunity, shouldBan: shouldBan, community: community):
            PersonBanEditorView(
                person: person,
                community: community,
                isBannedFromCommunity: isBannedFromCommunity,
                shouldBan: shouldBan
            )
        case let .post(post, scrollTargetedComment, communityContext, _):
            // TODO: don't embed at all?
            ExpandedPostView(post: post, tracker: nil, scrollTargetedComment: scrollTargetedComment) {
                CrossPostListView(post: post)
                    .padding(.horizontal, Constants.main.standardSpacing)
            }
            .environment(\.communityContext, communityContext)
        case let .postStub(post, _):
            PostStubResolutionPage(stub: post)
        case let .postDetails(post):
            PostDetailsView(post: post)
        case let .comment(comment, comments, showViewPostButton, exposeRemovedContent):
            CommentPage(
                comment: comment,
                initialComments: comments,
                showViewPostButton: showViewPostButton,
                exposeRemovedContent: exposeRemovedContent
            )
        case let .commentStub(comment, comments, showViewPostButton, exposeRemovedContent):
            CommentStubResolutionPage(
                stub: comment,
                comments: comments,
                showViewPostButton: showViewPostButton,
                exposeRemovedContent: exposeRemovedContent
            )
        case let .person(person, visitContext):
            PersonView(person: person, visitContext: visitContext)
        case let .personStub(person, visitContext):
            PersonStubResolutionPage(stub: person, visitContext: visitContext)
        case let .createComment(context, commentTreeTracker):
            if let view = CommentEditorView(context: context, commentTreeTracker: commentTreeTracker) {
                view
            } else {
                Text(verbatim: "Error: No active UserAccount")
            }
        case let .createCommentFromDraft(context, draftAuthor: draftAuthor, draft: draft, commentTreeTracker: commentTreeTracker):
            CommentEditorView(draftAuthor: draftAuthor, draft: draft, context: context, commentTreeTracker: commentTreeTracker)
        case let .editComment(comment, context: context):
            if let view = CommentEditorView(commentToEdit: comment, context: context) {
                view
            } else {
                Text(verbatim: "Error: No active UserAccount")
            }
        case let .editCommunity(community):
            CommunityDescriptionEditorView(community: community)
        case let .editNote(person):
            NoteEditorView(person: person)
        case let .createPost(
            community: community,
            title: title,
            content: content,
            type: type,
            nsfw: nsfw,
            feedLoader: feedLoader
        ):
            if let view = PostEditorView(
                community: community,
                title: title,
                content: content,
                type: type,
                nsfw: nsfw,
                feedLoader: feedLoader
            ) {
                view
            } else {
                Text(verbatim: "Error: No active UserAccount")
            }
        case let .editPost(post):
            PostEditorView(postToEdit: post, community: nil)
        case let .communityPicker(api: api, callback: callback):
            SearchSheetView(api: api) { (community: Community, navigation: NavigationLayer) in
                Button {
                    callback(community, navigation)
                } label: {
                    CommunityListRowBody(community, readout: .subscribers)
                        .tint(.themedPrimary)
                        .padding(.vertical, 6)
                        .background(.themedSecondaryGroupedBackground, in: .rect(cornerRadius: Constants.main.standardSpacing))
                }
            }
        case let .personPicker(api: api, filter: filter, callback: callback):
            SearchSheetView(api: api, filter: filter) { (person: Person, navigation: NavigationLayer) in
                Button {
                    callback(person, navigation)
                } label: {
                    PersonListRowBody(person)
                        .tint(.themedPrimary)
                        .padding(.vertical, 6)
                        .background(.themedSecondaryGroupedBackground, in: .rect(cornerRadius: Constants.main.standardSpacing))
                }
            }
        case let .instancePicker(callback: callback, requiredFeature: requiredFeature):
            SearchSheetView { (instance: InstanceSummary, navigation: NavigationLayer) in
                Button {
                    callback(instance, navigation)
                } label: {
                    InstanceListRowBody(instance)
                        .tint(.themedPrimary)
                        .padding(.vertical, 6)
                        .background(.themedSecondaryGroupedBackground, in: .rect(cornerRadius: Constants.main.standardSpacing))
                }
                .disabled(requiredFeature.map { !SiteSoftware(from: instance.software).supports($0) } ?? false)
            } header: {
                if requiredFeature != nil, requiredFeature != .signUp {
                    Text("This feature is not available on all instances.")
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.themedCaution.opacity(0.2), in: .rect(cornerRadius: Constants.main.standardSpacing))
                        .foregroundStyle(.themedCaution)
                        .padding(.horizontal, Constants.main.standardSpacing)
                        .padding(.bottom, Constants.main.halfSpacing)
                } else if let errorDetails = MlemStats.main.errorDetails {
                    ErrorView(errorDetails)
                        .padding(.top, 40)
                }
            }
        case let .languagePicker(selectedLanguages: selectedLanguages, callback: callback):
            LanguagePickerSheetView(selectedLanguages: selectedLanguages, callback: callback)
        case let .instance(instance, visitContext):
            InstanceView(instance: instance, visitContext: visitContext)
        case let .instanceStub(instance, targetPage):
            InstanceStubResolutionPage(stub: instance, targetPage: targetPage)
        case let .instanceOpinionList(instance: instance, opinionType: opinionType, data: data):
            FediseerOpinionListView(instance: instance, opinionType: opinionType, fediseerData: data)
        case .fediseerInfo:
            FediseerInfoView()
        case let .instanceUptime(instance, uptimeData):
            InstanceUptimeView(instance: instance, uptimeData: uptimeData)
        case let .deleteAccount(account):
            DeleteAccountView(account: account)
        case let .bypassImageProxy(callback):
            BypassProxyWarningSheet(callback: callback)
        case let .confirmUpload(imageManager: imageManager, uploadApi: uploadApi, callback: callback):
            UploadConfirmationView(
                imageManager: imageManager,
                uploadApi: uploadApi,
                callback: callback
            )
        case let .rulesList(model, callback):
            RulesPickerView(model: model, callback: callback)
        case .blockList:
            BlockListView()
        case let .advancedSorting(sort):
            AdvancedSortView(selectedSort: sort)
        case let .votesList(target):
            VotesListView(target: target)
        case let .messageFeed(person, messageContent: messageContent, focusTextField: focusTextField, editing: editing):
            MessageFeedView(
                person: person,
                messageContent: messageContent,
                focusTextField: focusTextField,
                editing: editing
            )
        case let .modlog(target, targetPerson, moderatorPerson):
            ModlogView(initialTarget: target, targetPerson: targetPerson, moderatorPerson: moderatorPerson)
        case let .denyApplication(application):
            RegistrationApplicationDenialEditorView(application: application)
        case let .exportPostImage(post):
            ExportablePostEditorView(post: post)
        case let .exportCommentImage(comment, tracker):
            ExportableCommentEditorView(comment: comment, commentTreeTracker: tracker)
        case let .actionSheet(sections, environment, configuration):
            ActionSheet(
                sections: sections,
                environment: environment,
                configuration: configuration
            )
        case .unavailableContentInfo:
            UnavailableContentInfoView()
        case let .unsupportedVersion(account):
            UnsupportedVersionWarningView(account: account)
        case let .authHandoff(session: session, personHandle: personHandle, defaultAccount: defaultAccount, serviceName: serviceName):
            AuthHandoffView(
                session: session,
                personHandle: personHandle,
                openedFromInAppBrowser: false,
                defaultAccount: defaultAccount,
                serviceName: serviceName
            )
        case .drafts:
            DraftsView()
        case .dummy:
            {
                assertionFailure()
                return EmptyView()
            }()
        }
    }
}
