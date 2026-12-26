//
//  FavoriteEventsViewModel.swift
//  Common
//
//  Created by Ricardo Santos on 22/08/24.
//

import Foundation
import SwiftUI
//
import DevTools
import Common
import DesignSystem
import Domain

//
// MARK: - Coordinator
//
struct FavoriteEventsViewCoordinator: View, ViewCoordinatorProtocol {
    // MARK: - ViewCoordinatorProtocol
    @Environment(ConfigurationViewModel.self) var configuration
    @EnvironmentObject var parentCoordinator: RouterViewModel
    @StateObject var coordinator = RouterViewModel()
    var presentationStyle: ViewPresentationStyle

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss
    // MARK: - Body & View
    var body: some View {
        buildScreen(.favoriteEvents, presentationStyle: .notApplied)
            .sheet(item: $coordinator.sheetLink) { screen in
                buildScreen(screen, presentationStyle: .sheet)
            }
            .fullScreenCover(item: $coordinator.coverLink) { screen in
                buildScreen(screen, presentationStyle: .fullScreenCover)
            }
    }

    var screenRegistry: ScreenBuilderRegistry {
        let coordinator = coordinator
        let configuration = configuration
        let parentCoordinator = parentCoordinator
        var registry = ScreenBuilderRegistry()
        registry.register { screen, _ in
            guard case .favoriteEvents = screen else { return nil }
            return AnyView(FavoriteEventsView(dependencies: .init(
                model: .init(),
                onShouldDisplayTrackedLog: { trackerLog in
                    coordinator.coverLink = .eventLogDetails(model: .init(trackedLog: trackerLog))
                },
                onShouldDisplayTrackedEntity: { model in
                    coordinator.coverLink = .eventDetails(model: .init(event: model))
                },
                onShouldDisplayNewTrackedEntity: {
                    coordinator.coverLink = .eventDetails(model: nil)
                },
                dataBaseRepository: configuration.dataBaseRepository
            )))
        }
        registry.register(ScreenBuilderRegistry.makeEventLogDetailsFactory(
            configuration: configuration, parentCoordinator: parentCoordinator))
        registry.register(ScreenBuilderRegistry.makeEventDetailsFactory(
            configuration: configuration, parentCoordinator: parentCoordinator))
        return registry
    }
}

//
// MARK: - View
//

struct FavoriteEventsView: View, ViewProtocol {
    // MARK: - ViewProtocol
    @Environment(\.colorScheme) var colorScheme
    @State var viewModel: FavoriteEventsViewModel
    let onShouldDisplayNewTrackedEntity: () -> Void
    let onShouldDisplayTrackedEntity: (Model.TrackedEntity) -> Void
    public init(dependencies: FavoriteEventsViewModel.Dependencies) {
        DevTools.Log.debug(.viewInit("\(Self.self)"), .view)
        _viewModel = State(initialValue: .init(dependencies: dependencies))
        self.onShouldDisplayNewTrackedEntity = dependencies.onShouldDisplayNewTrackedEntity
        self.onShouldDisplayTrackedEntity = dependencies.onShouldDisplayTrackedEntity
    }

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss
    private let cancelBag: CancelBag = .init()
    @StateObject var locationViewModel: Common.SharedLocationManagerViewModel = .shared
    @State private var pickDateForTracker: Model.TrackedEntity?

    // MARK: - Body & View
    var body: some View {
        content
            .baseScreen(
                sender: "\(Self.self)",
                appScreen: .favoriteEvents,
                viewModel: viewModel).onAppear {
                viewModel.send(.didAppear)
                // onDisappear stops the location, and onChange only fires when the value changes
                // The permission is only requested on the first tap of a counter that uses it
                if viewModel.isLocationTrackingNeeded, !Common.SharedLocationManager.permissionWasNeverRequested {
                    locationViewModel.start(sender: "\(Self.self)")
                }
            }.onDisappear {
                viewModel.send(.didDisappear)
                locationViewModel.stop(sender: "\(Self.self)")
            }
            .sheet(item: $pickDateForTracker) { model in
                LogEarlierPickerView { date in
                    viewModel.send(.addPastEvent(trackedEntityId: model.id, date: date))
                }
            }
            .onChange(of: viewModel.isLocationTrackingNeeded) { _, isNeeded in
                if isNeeded, !Common.SharedLocationManager.permissionWasNeverRequested {
                    locationViewModel.start(sender: "\(Self.self)")
                } else {
                    locationViewModel.stop(sender: "\(Self.self)")
                }
            }
    }

    var content: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                Header(text: "Favorites".localizedMissing)
                if viewModel.favorits.isEmpty {
                    SwiftUIUtils.FixedVerticalSpacer(height: screenHeight * 0.2)
                    EmptyStateView(
                        systemImageName: "star",
                        title: "No favorites yet".localizedMissing,
                        subTitle: "You don't have any \(AppConstants.entityNamePlural.lowercased()) marked as favorite.".localizedMissing,
                        buttonText: "Create your first \(AppConstants.entityNameSingle.lowercased())".localizedMissing,
                        accessibility: .emptyStateAddButton,
                        onButtonTap: {
                            onShouldDisplayNewTrackedEntity()
                        })
                    Spacer()
                } else {
                    Spacer()
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMargin)
                    ForEach(viewModel.favorits, id: \.self) { model in
                        CounterView(
                            model: model,
                            minimalDisplay: false,
                            onChange: { number in
                                Common_Logs.debug(number)
                            },
                            onDigitTapGesture: {
                                model.sound.play()
                                if model.locationRelevant {
                                    locationViewModel.start(sender: "\(Self.self)")
                                }
                                viewModel.send(.addNewEvent(trackedEntityId: model.id))
                            }, onInfoTapGesture: { model in
                                onShouldDisplayTrackedEntity(model)
                            })
                            .contextMenu {
                                LogEarlierMenu(onSelect: { date in
                                    viewModel.send(.addPastEvent(trackedEntityId: model.id, date: date))
                                }, onPickDate: {
                                    pickDateForTracker = model
                                })
                            }
                        if let last = Model.TrackerInsights(dates: (model.cascadeEvents ?? []).map(\.recordDate)).lastText {
                            Text(last)
                                .fontSemantic(.footnote)
                                .textColor(ColorSemantic.labelSecondary.color)
                        }
                        SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMargin)
                    }
                    SyncMonitorView()
                    Spacer()
                }
            }
        }
        .paddingHorizontal(SizeNames.defaultMarginSmall)
        .padding(.top)
    }
}

//
// MARK: - Preview
//

#if canImport(SwiftUI) && DEBUG
#Preview {
    FavoriteEventsViewCoordinator(presentationStyle: .fullScreenCover)
        .environment(ConfigurationViewModel.defaultForPreviews)
        .environmentObject(RouterViewModel())
}
#endif
