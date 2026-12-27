//
//  EventDetailsViewModel.swift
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
struct EventDetailsViewCoordinator: View, ViewCoordinatorProtocol {
    // MARK: - ViewCoordinatorProtocol
    @Environment(ConfigurationViewModel.self) var configuration
    @EnvironmentObject var parentCoordinator: RouterViewModel
    @StateObject var coordinator = RouterViewModel()
    var presentationStyle: ViewPresentationStyle

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss
    let model: EventDetailsModel?

    // MARK: - Body & View
    var body: some View {
        buildScreen(.eventDetails(model: model), presentationStyle: presentationStyle)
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
        let dismiss = dismiss
        let selfPresentationStyle = presentationStyle
        var registry = ScreenBuilderRegistry()
        registry.register { screen, style in
            guard case .eventDetails(let model) = screen else { return nil }
            return AnyView(EventDetailsView(dependencies: .init(
                model: model,
                onPerformRouteBack: {
                    switch selfPresentationStyle {
                    case .notApplied: ()
                    case .navigation:
                        coordinator.coverLink = nil
                        parentCoordinator.coverLink = nil
                        parentCoordinator.navigateBack()
                    case .sheet: ()
                    case .fullScreenCover:
                        coordinator.coverLink = nil
                        parentCoordinator.coverLink = nil
                        parentCoordinator.navigateBack()
                        dismiss()
                    }
                },
                onShouldDisplayTrackedLog: { trackedLog in
                    coordinator.coverLink = .eventLogDetails(model: .init(trackedLog: trackedLog))
                },
                dataBaseRepository: configuration.dataBaseRepository,
                presentationStyle: selfPresentationStyle
            )))
        }
        registry.register(ScreenBuilderRegistry.makeEventLogDetailsFactory(
            configuration: configuration, parentCoordinator: parentCoordinator))
        return registry
    }
}

//
// MARK: - View
//

struct EventDetailsView: View, ViewProtocol {
    // MARK: - ViewProtocol
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.analyticsManager) private var analyticsManager
    @State var viewModel: EventDetailsViewModel
    public init(dependencies: EventDetailsViewModel.Dependencies) {
        DevTools.Log.debug(.viewInit("\(Self.self)"), .view)
        _viewModel = State(initialValue: .init(dependencies: dependencies))
        self.onPerformRouteBack = dependencies.onPerformRouteBack
        self.presentationStyle = dependencies.presentationStyle
    }

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss
    @State var onEdit: Bool = false
    @State private var isPickingDate = false
    @State var locationSwitchIsOn: Bool = false
    @State var eventNameCopy: String = ""
    @State var eventInfoCopy: String = ""
    @State var eventFavoriteCopy: Bool = false
    @State var eventLocationRelevantCopy: Bool = false
    @State var eventArchivedCopy: Bool = false
    @State var eventSoundEffectCopy: String = ""
    @State var eventCategoryCopy: String = ""
    @StateObject var locationViewModel: Common.SharedLocationManagerViewModel = .shared
    private let presentationStyle: ViewPresentationStyle
    private let onPerformRouteBack: () -> Void
    private let cancelBag: CancelBag = .init()

    // MARK: - Body & View
    var body: some View {
        content
            .baseScreen(
                sender: "\(Self.self)",
                appScreen: .eventDetails(model: .init(event: .random(cascadeEvents: []))),
                viewModel: viewModel,
                navigationViewModel: navigationViewModel).onAppear {
                viewModel.send(.didAppear)
                // onChange only fires when the value changes, not for an event that already needs location
                if viewModel.trackedEntity?.locationRelevant ?? false, !Common.SharedLocationManager.permissionWasNeverRequested {
                    locationViewModel.start(sender: "\(Self.self)")
                }
            }.onDisappear {
                viewModel.send(.didDisappear)
                locationViewModel.stop(sender: "\(Self.self)")
            }
            .sheet(isPresented: $isPickingDate) {
                LogEarlierPickerView { date in
                    viewModel.send(.addPastLog(date: date))
                }
            }
            .onChange(of: viewModel.isNewEvent) { _, isNew in
                if isNew {
                    onEdit = true
                } else {
                    onEdit = false
                }
            }
            .onChange(of: viewModel.trackedEntity?.locationRelevant ?? false) { _, locationRelevant in
                DevTools.Log.debug(.valueChanged("\(Self.self)", "locationRelevant", locationRelevant.description), .view)
                if locationRelevant {
                    locationViewModel.start(sender: "\(Self.self)")
                } else {
                    locationViewModel.stop(sender: "\(Self.self)")
                }
            }
    }

    var content: some View {
        ZStack {
            ScrollView(showsIndicators: true) {
                LazyVStack(spacing: 0) {
                    section1Header
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                    Divider()
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                    section2MainDetails
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                    if !viewModel.isNewEvent {
                        section3ExtraDetails
                    }
                }
            }
            if viewModel.confirmationSheetType != nil {
                confirmationSheet
            }
            TipView(tip: $viewModel.tip)
        }
        .animation(.default, value: onEdit)
        .onChange(of: viewModel.trackedEntityUpdated) { _, _ in
            updateStateCopyWithViewModelCurrentState()
        }.onAppear {
            updateStateCopyWithViewModelCurrentState()
        }
        .paddingHorizontal(SizeNames.defaultMarginSmall)
        .padding(.top)
    }
}

//
// MARK: - Auxiliar Views
//
fileprivate extension EventDetailsView {
    @ViewBuilder
    var section1Header: some View {
        if presentationStyle == .fullScreenCover {
            Header(text: title, hasCloseButton: true, onBackOrCloseClick: {
                dismiss()
            })
        } else {
            EmptyView()
        }
    }

    @ViewBuilder
    var section2MainDetails: some View {
        HStack {
            Spacer()
            Text("Details".localizedMissing)
                .fontSemantic(.headlineBold)
                .textColor(ColorSemantic.labelPrimary.color)
            Spacer()
        }
        SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMargin)
        LazyVStack(spacing: 0) {
            EditableTitleAndValueView(
                title: "Name".localizedMissing,
                placeholder: "Name".localizedMissing,
                onEdit: $onEdit,
                originalValue: viewModel.trackedEntity?.name ?? "",
                changedValue: $eventNameCopy,
                accessibility: .txtName)
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            EditableTitleAndValueView(
                title: "Info".localizedMissing,
                placeholder: "Info".localizedMissing,
                onEdit: $onEdit,
                originalValue: (viewModel.trackedEntity?.info ?? "").isEmpty ? "No info yet".localizedMissing : viewModel.trackedEntity?.info ?? "",
                changedValue: $eventInfoCopy,
                accessibility: .txtInfo)
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            EditableTitleAndValueToggleView(
                title: "Favorite".localizedMissing,
                onEdit: $onEdit,
                originalValue: viewModel.trackedEntity?.favorite ?? false,
                changedValue: $eventFavoriteCopy,
                accessibility: .toggleFavorits)
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            EditableTitleAndValueToggleView(
                title: "Grab user location when adding new".localizedMissing,
                onEdit: $onEdit,
                originalValue: viewModel.trackedEntity?.locationRelevant ?? false,
                changedValue: $eventLocationRelevantCopy,
                accessibility: .undefined)
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            if !viewModel.isNewEvent {
                EditableTitleAndValueToggleView(
                    title: "Archived".localizedMissing,
                    onEdit: $onEdit,
                    originalValue: viewModel.trackedEntity?.archived ?? false,
                    changedValue: $eventArchivedCopy,
                    accessibility: .undefined)
                SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            }
            categoryView
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            soundEffectsView
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
        }
        .paddingRight(SizeNames.size_1.cgFloat)
        .paddingLeft(SizeNames.size_1.cgFloat)
        if viewModel.isNewEvent {
            TextButton(
                onClick: {
                    analyticsManager.handleButtonClickEvent(
                        buttonType: .primary,
                        label: "Save \(AppConstants.entityNameSingle)",
                        sender: "\(Self.self)",
                        properties: [:])
                    onConfirmEdit()
                },
                text: "Save \(AppConstants.entityNameSingle)".localizedMissing,
                alignment: .center,
                style: .secondary,
                background: .primary,
                enabled: canSaveNewEvent,
                accessibility: .saveButton)
        } else {
            VStack(spacing: 0) {
                EditView(
                    onEdit: $onEdit,
                    onConfirmEdit: onConfirmEdit,
                    onCancelEdit: onCancelEdit)
                if !onEdit {
                    TextButton(
                        onClick: {
                            analyticsManager.handleButtonClickEvent(
                                buttonType: .primary,
                                label: "Delete",
                                sender: "\(Self.self)",
                                properties: [:])
                            viewModel.send(.deleteEvent(confirmed: false))
                        },
                        text: "Delete \(AppConstants.entityNameSingle)".localizedMissing,
                        alignment: .center,
                        style: .textOnly,
                        background: .danger,
                        accessibility: .deleteButton)
                    Divider()
                }
            }
        }
    }

    @ViewBuilder
    var section3ExtraDetails: some View {
        if !onEdit {
            counterView
            if let trackedEntity = viewModel.trackedEntity, !(trackedEntity.cascadeEvents ?? []).isEmpty {
                SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                Divider()
                SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                TrackerInsightsView(tracker: trackedEntity)
            }
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            Divider()
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            listView
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
        }
    }

    var canSaveNewEvent: Bool {
        !eventNameCopy.trim.isEmpty
    }

    @ViewBuilder
    var categoryView: some View {
        if onEdit {
            CategoryPickerView(selected: $eventCategoryCopy) { _ in }
        } else {
            TitleAndValueView(
                title: "Category".localizedMissing,
                value: viewModel.trackedEntity?.category.localized ?? "",
                style: .horizontal)
        }
    }

    @ViewBuilder
    var soundEffectsView: some View {
        if onEdit {
            SoundPickerView(selected: $eventSoundEffectCopy) { _ in }
        } else {
            TitleAndValueView(
                title: "Sound effect".localizedMissing,
                value: viewModel.trackedEntity?.sound.localized ?? "",
                style: .horizontal)
        }
    }

    @ViewBuilder
    var counterView: some View {
        if !viewModel.isNewEvent, viewModel.trackedEntity != nil {
            HStack {
                Spacer()
                Text("Counter".localizedMissing)
                    .fontSemantic(.headlineBold)
                    .textColor(ColorSemantic.labelPrimary.color)
                Spacer()
            }
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            ForEach([viewModel.trackedEntity!], id: \.self) { model in
                CounterView(
                    model: model,
                    minimalDisplay: true,
                    onChange: { number in
                        Common_Logs.debug(number)
                    },
                    onDigitTapGesture: {
                        if model.locationRelevant {
                            locationViewModel.start(sender: "\(Self.self)")
                        }
                        viewModel.send(.addNewLog)
                        model.sound.play()
                    }, onInfoTapGesture: { _ in

                    })
                    .contextMenu {
                        LogEarlierMenu(onSelect: { date in
                            viewModel.send(.addPastLog(date: date))
                        }, onPickDate: {
                            isPickingDate = true
                        })
                    }
            }
            if !(viewModel.trackedEntity?.cascadeEvents?.isEmpty ?? true) {
                TextButton(
                    onClick: {
                        analyticsManager.handleButtonClickEvent(
                            buttonType: .primary,
                            label: "Reset",
                            sender: "\(Self.self)",
                            properties: [:])
                        viewModel.send(.resetAllOccurrences(confirmed: false))
                    },
                    text: "Reset counter".localizedMissing,
                    alignment: .center,
                    style: .textOnly,
                    background: .danger,
                    accessibility: .resetButton)
            }
        }
    }

    @ViewBuilder
    var listView: some View {
        if let logs = viewModel.logs, !logs.isEmpty {
            HStack {
                Spacer()
                Text("All \(AppConstants.entityOccurrenceNamePlural1.lowercased())".localizedMissing)
                    .fontSemantic(.headlineBold)
                    .textColor(ColorSemantic.labelPrimary.color)
                Spacer()
            }
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMargin)
            LazyVStack {
                ForEach(logs, id: \.self) { model in
                    ListItemView(
                        title: model.title,
                        subTitle: model.value,
                        systemImage: ("", .clear),
                        onTapGesture: {
                            viewModel.send(.usedDidTappedLogEvent(trackedLogId: model.id))
                        })
                }
            }
        }
    }
}

//
// MARK: - Auxiliar
//
fileprivate extension EventDetailsView {
    var title: String {
        "\(AppConstants.entityNameSingle) details".localizedMissing
    }

    var navigationViewModel: BaseView.NavigationViewModel? {
        guard presentationStyle == .navigation else {
            return nil
        }
        return .custom(onBackButtonTap: { onPerformRouteBack() }, title: title)
    }

    func updateViewModelWithStateCopy() {
        if viewModel.trackedEntity?.name != eventNameCopy {
            viewModel.trackedEntity?.name = eventNameCopy
        }
        if viewModel.trackedEntity?.info != eventInfoCopy {
            viewModel.trackedEntity?.info = eventInfoCopy
        }
        if viewModel.trackedEntity?.favorite != eventFavoriteCopy {
            viewModel.trackedEntity?.favorite = eventFavoriteCopy
        }
        if viewModel.trackedEntity?.locationRelevant != eventLocationRelevantCopy {
            viewModel.trackedEntity?.locationRelevant = eventLocationRelevantCopy
        }
        if viewModel.trackedEntity?.archived != eventArchivedCopy {
            viewModel.trackedEntity?.archived = eventArchivedCopy
        }
        if viewModel.trackedEntity?.sound.localized != eventSoundEffectCopy {
            viewModel.trackedEntity?.sound = SoundEffect.with(localized: eventSoundEffectCopy) ?? .none
        }
        if viewModel.trackedEntity?.category.localized != eventCategoryCopy {
            viewModel.trackedEntity?.category = HitHappensEventCategory.with(localized: eventCategoryCopy) ?? .none
        }
    }

    func updateStateCopyWithViewModelCurrentState() {
        if viewModel.trackedEntity?.name != eventNameCopy {
            eventNameCopy = viewModel.trackedEntity?.name ?? ""
        }
        if viewModel.trackedEntity?.info != eventInfoCopy {
            eventInfoCopy = viewModel.trackedEntity?.info ?? ""
        }
        if viewModel.trackedEntity?.favorite != eventFavoriteCopy {
            eventFavoriteCopy = viewModel.trackedEntity?.favorite ?? false
        }
        if viewModel.trackedEntity?.locationRelevant != eventLocationRelevantCopy {
            eventLocationRelevantCopy = viewModel.trackedEntity?.locationRelevant ?? false
        }
        if viewModel.trackedEntity?.archived != eventArchivedCopy {
            eventArchivedCopy = viewModel.trackedEntity?.archived ?? false
        }
        if viewModel.trackedEntity?.sound.localized != eventSoundEffectCopy {
            eventSoundEffectCopy = viewModel.trackedEntity?.sound.localized ?? ""
        }
        if viewModel.trackedEntity?.category.localized != eventCategoryCopy {
            eventCategoryCopy = viewModel.trackedEntity?.category.localized ?? ""
        }
    }

    func onConfirmEdit() {
        updateViewModelWithStateCopy()
        viewModel.send(.saveEvent)
    }

    func onCancelEdit() {
        viewModel.send(.reload)
//        updateStateCopyWithViewModelCurrentState()
    }
}

//
// MARK: Confirmation Sheet View & UserMessage View
//

extension EventDetailsView {
    var confirmationSheet: some View {
        @State var isOpen = Binding<Bool>(
            get: { viewModel.confirmationSheetType != nil },
            set: { if !$0 { viewModel.confirmationSheetType = nil } })
        return ConfirmationSheetV2(
            isOpen: isOpen,
            title: viewModel.confirmationSheetType!.title,
            subTitle: viewModel.confirmationSheetType!.subTitle,
            confirmationAction: {
                guard let sheetType = viewModel.confirmationSheetType else {
                    return
                }
                switch sheetType {
                case .delete:
                    viewModel.send(.deleteEvent(confirmed: true))
                case .resetOccurrences:
                    viewModel.send(.resetAllOccurrences(confirmed: true))
                }
            })
    }
}

//
// MARK: - Preview
//

#if canImport(SwiftUI) && DEBUG
#Preview("Existing") {
    EventDetailsViewCoordinator(
        presentationStyle: .fullScreenCover, model: .init(event: .random(cascadeEvents: [
            .random,
            .random
        ])))
        .environment(ConfigurationViewModel.defaultForPreviews)
        .environmentObject(RouterViewModel())
}

#Preview("New") {
    EventDetailsViewCoordinator(presentationStyle: .fullScreenCover, model: nil)
        .environment(ConfigurationViewModel.defaultForPreviews)
        .environmentObject(RouterViewModel())
}
#endif
