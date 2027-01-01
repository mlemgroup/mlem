//
//  FeedSortPicker.swift
//  Mlem
//
//  Created by Sjmarf on 10/08/2024.
//

import ComponentViews
import Icons
import MlemMiddleware
import SwiftUI
import Theming

struct FeedSortPicker: View {
    @Environment(AppState.self) var appState
    @Environment(NavigationLayer.self) var navigation
    @Environment(\.toolbarVerticalEdge_) var toolbarVerticalEdge
    @Setting(\.post_defaultSort) var defaultSort
    
    let showTopTimescaleInIcon: Bool
    @Binding var value: Value
    
    init(sort: Binding<PostSortType>, showTopTimescaleInIcon: Bool = false) {
        self._value = .init(get: { .known(sort.wrappedValue) }, set: {
            if let sortType = $0.sortType {
                sort.wrappedValue = sortType
            } else {
                assertionFailure()
            }
        })
        self.showTopTimescaleInIcon = showTopTimescaleInIcon
    }
    
    init(feedLoader: CommunityPostFeedLoader?, showTopTimescaleInIcon: Bool = false) {
        self._value = .init(get: {
            if let feedLoader {
                .known(feedLoader.sortType)
            } else {
                .unknown
            }
        }, set: { value in
            if let sort = value.sortType {
                Task { @MainActor in
                    do {
                        try await feedLoader?.changeSortType(to: sort, forceRefresh: false)
                    } catch {
                        handleError(error)
                    }
                }
            }
        })
        self.showTopTimescaleInIcon = showTopTimescaleInIcon
    }

    init(feedLoader: AggregatePostFeedLoader?, showTopTimescaleInIcon: Bool = false) {
        self._value = .init(get: {
            if let feedLoader {
                .known(feedLoader.sortType)
            } else {
                .unknown
            }
        }, set: { value in
            if let sort = value.sortType {
                Task { @MainActor in
                    do {
                        try await feedLoader?.changeSortType(to: sort, forceRefresh: false)
                    } catch {
                        handleError(error)
                    }
                }
            }
        })
        self.showTopTimescaleInIcon = showTopTimescaleInIcon
    }
    
    var body: some View {
        Menu {
            Section {
                ForEach(nonTopSortTypes, id: \.self) { type in
                    Toggle(
                        type.label(),
                        icon: type.icon,
                        isOn: .init(get: { value.sortType == type }, set: { _ in value = .known(type) })
                    )
                }
                if collapseTopSorts {
                    Menu("Top...", icon: .lemmy.topSort) {
                        topResultsView
                    }
                }
            }
            if !collapseTopSorts {
                Section("Top...") {
                    topResultsView
                }
            }
            Section {
                Button("More...", icon: .general.toolbarMenu) {
                    navigation.openSheet(.advancedSorting(.init(get: {
                        value.sortType ?? .hot
                    }, set: {
                        value = .known($0)
                    })))
                }
            }
        } label: {
            labelView
        }
        .disabled(!appState.firstApi.contextIsFetched)
    }

    @ViewBuilder
    var topResultsView: some View {
        ForEach(topSortTypes, id: \.self) { type in
            Toggle(
                type.label(timeRangeFormat: .timescaleFull),
                icon: type.icon,
                isOn: .init(get: { value.sortType == type }, set: { _ in
                    value = .known(type)
                })
            )
        }
    }

    @ViewBuilder
    var labelView: some View {
        VStack {
            if showTopTimescaleInIcon, let sort = displayedSortType, sort.isTop {
                Group {
                    if toolbarVerticalEdge == nil {
                        horizontalTopLabelView(sort)
                    } else {
                        Text(sort.label(timeRangeFormat: .timescaleAbbreviated))
                    }
                }
                .accessibilityLabel(sort.label(timeRangeFormat: .topAndTimescale))
            } else if let sortType = displayedSortType {
                Label(sortType.label(timeRangeFormat: topSortTypes.count == 1 ? .topOnly : .topAndTimescale), icon: sortType.icon)
            }
        }
        .animation(.easeOut(duration: 0.4), value: value == .unknown)
    }

    private var displayedSortType: PostSortType? {
        value.sortType ?? .init(defaultSort)
    }

    @ViewBuilder
    func horizontalTopLabelView(_ sort: PostSortType) -> some View {
        HStack {
            Image(icon: .lemmy.topSort)
                .imageScale(.small)
            Text(sort.label(timeRangeFormat: .timescaleAbbreviated))
                .font(.body)
                .fontDesign(.rounded)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
    }
}
