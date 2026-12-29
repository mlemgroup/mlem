//
//  SubscriptionListView.swift
//  Mlem
//
//  Created by Sjmarf on 11/05/2024.
//

import Icons
import MlemMiddleware
import SwiftUI
@_spi(Advanced) import SwiftUIIntrospect

struct SubscriptionListView: View {
    @Environment(AppState.self) private var appState
    @Environment(NavigationLayer.self) private var navigation
    @Environment(TabReselectTracker.self) var tabReselectTracker
    @Environment(\.defaultMinListRowHeight) var defaultMinListRowHeight
    
    @Setting(\.subscriptions_sort) private var sort
    
    @State var noDetail: Bool = false
    
    var feedOptions: [ListingType] {
        ListingType.cases(for: appState.firstAccount.accountType, api: appState.firstApi)
    }
    
    @State var sectionScroller: Int = 0
    @State var errorDetails: ErrorDetails?
    
    @Weak var form: UICollectionView?
    
    var detailDisplayed: Bool {
        if UIDevice.isPad {
            noDetail ? false : navigation.path.isEmpty
        } else {
            navigation.path.isEmpty
        }
    }
    
    var subscriptions: SubscriptionList? {
        (appState.firstSession as? UserSession)?.subscriptions
    }
    
    var sectionIndicesShown: Bool {
        !UIDevice.isPad && sort == .alphabetical && (subscriptions?.communities.count ?? 0) > 10
    }
    
    var body: some View {
        content
            .listSectionIndexVisibility(sectionIndicesShown ? .visible : .hidden)
            .listStyle(.sidebar)
            .navigationTitle("Feeds")
    }
    
    @ViewBuilder
    var content: some View {
        let sections = subscriptions?.visibleSections(sort: sort) ?? []
        
        Form(tint: .themedPrimary) {
            feeds
                .sectionIndexLabel("★")
            
            if AccountsTracker.main.isEmpty {
                Section {
                    signedOutInfoView
                        .listRowBackground(Color.clear)
                }
            }
            if let errorDetails {
                Section {
                    ErrorView(errorDetails)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            } else {
                ForEach(sections) { section in
                    SubscriptionListSectionView(section: section, sectionIndicesShown: sectionIndicesShown)
                        .id(section.label)
                }
                .scrollTargetLayout()
            }
        }
        .environment(\.defaultMinListRowHeight, 0)
        .environment(\.originalMinListRowHeight, defaultMinListRowHeight)
        .quickSwipeCornerRadius(24)
        .onChange(of: sectionScroller) {
            form?.scrollToItem(at: .init(row: 0, section: sectionScroller), at: .centeredVertically, animated: false)
        }
        .foregroundStyle(.themedPrimary)
        .toolbar {
            if !(subscriptions?.communities.isEmpty ?? true) {
                Menu("Sort", icon: sort.icon) {
                    ForEach(SubscriptionListSort.allCases, id: \.self) { item in
                        Toggle(
                            item.label,
                            icon: item.icon,
                            isOn: .init(
                                get: { sort == item },
                                set: { _ in sort = item }
                            )
                        )
                    }
                }
            }
        }
        .onChange(of: tabReselectTracker.flag) {
            // normal reselect tracker does not work here thanks to NavigationSplitView, so we need to implement a custom one
            if detailDisplayed, tabReselectTracker.flag, tabReselectTracker.detailClaims.isEmpty {
                tabReselectTracker.reset()
                form?.scrollToItem(at: .init(row: 0, section: 0), at: .bottom, animated: true)
            }
        }
        .onChange(of: (appState.firstSession as? UserSession)?.subscriptionListErrorDetails) {
            if let details = (appState.firstSession as? UserSession)?.subscriptionListErrorDetails {
                errorDetails = details
            }
        }
        .scrollIndicators(sectionIndicesShown ? .hidden : .visible)
        .refreshable {
            do {
                try await subscriptions?.refresh()
                errorDetails = nil
            } catch {
                errorDetails = handleErrorWithDetails(error)
            }
        }
        .background(.themedBackground)
    }
    
    @ViewBuilder
    var feeds: some View {
        Section {
            ForEach(feedOptions, id: \.hashValue) { feedOption in
                SubscriptionListNavigationButton(.feeds(feedOption), withPadding: false) {
                    HStack(spacing: 15) {
                        FeedIconView(
                            feedDescription: feedOption.description,
                            size: appState.firstSession is GuestSession ? 36 : 28
                        )
                        VStack(alignment: .leading) {
                            Text(feedOption.description.label)
                            if appState.firstSession is GuestSession {
                                Text(feedOption.description.subtitle)
                                    .font(.footnote)
                                    .foregroundStyle(.themedSecondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
            }
        }
    }
    
    @ViewBuilder
    var signedOutInfoView: some View {
        VStack {
            Image(systemName: "list.bullet")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 50)
                .foregroundStyle(.themedTertiary)
                .padding(.bottom, 5)
            Text("Your subscriptions live here.")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Log in or sign up to view your subscriptions.")
            HStack {
                Button {
                    navigation.openSheet(.logIn(.pickInstance))
                } label: {
                    Text("Log In")
                        .frame(minWidth: 80)
                }
                Button {
                    navigation.openSheet(.signUp())
                } label: {
                    Text("Sign Up")
                        .frame(minWidth: 80)
                }
            }
            .tint(.themedSecondary)
            .buttonStyle(.bordered)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.themedSecondary)
    }
}

private struct SubscriptionListSectionView: View {
    let section: SubscriptionListSection
    let sectionIndicesShown: Bool
    
    var body: some View {
        Section(section.label) {
            ForEach(section.communities) { (community: Community) in
                SubscriptionListItemView(
                    community: community,
                    section: section,
                    sectionIndicesShown: sectionIndicesShown
                )
            }
        }
        .sectionIndexLabel(section.showInScroller ? section.label : nil)
    }
}

enum SubscriptionListSort: String, CaseIterable, Codable {
    case alphabetical
    case instance
    
    var label: LocalizedStringResource {
        switch self {
        case .alphabetical: "Name"
        case .instance: "Instance"
        }
    }
    
    var icon: Icon {
        switch self {
        case .alphabetical: .lemmy.alphabeticalSort
        case .instance: .settings.qualifiedLabel
        }
    }
}

struct SubscriptionListSection: Identifiable {
    let label: String
    var icon: Icon?
    let communities: [Community]
    let showInScroller: Bool
    
    init(label: String, icon: Icon? = nil, communities: [Community], showInScroller: Bool = true) {
        self.label = label
        self.icon = icon
        self.communities = communities
        self.showInScroller = showInScroller
    }
    
    var id: String { label }
}

private extension SubscriptionList {
    func visibleSections(sort: SubscriptionListSort) -> [SubscriptionListSection] {
        var sections: [SubscriptionListSection] = .init()
        if !favorites.isEmpty {
            sections.append(.init(
                label: String(localized: "Favorites"),
                icon: .lemmy.favorited,
                communities: favorites,
                showInScroller: false))
        }
        switch sort {
        case .alphabetical:
            for section in alphabeticSections.sorted(by: { $0.key ?? "~" < $1.key ?? "~" }) {
                sections.append(.init(label: section.key ?? "#", communities: section.value))
            }
        case .instance:
            for section in instanceSections.sorted(by: { $0.key ?? "~" < $1.key ?? "~" }) {
                sections.append(.init(label: section.key ?? String(localized: "Other"), communities: section.value))
            }
        }
        
        return sections
    }
}

extension EnvironmentValues {
    @Entry var originalMinListRowHeight: CGFloat = 0
}
