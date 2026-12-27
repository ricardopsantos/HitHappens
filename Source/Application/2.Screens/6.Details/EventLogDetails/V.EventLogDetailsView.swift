//
//  EventLogDetailsViewModel.swift
//  Common
//
//  Created by Ricardo Santos on 22/08/24.
//

import Foundation
import SwiftUI
import MapKit
//
import DevTools
import Common
import DesignSystem
import Domain

//
// MARK: - Coordinator
//
struct EventLogDetailsViewCoordinator: View, ViewCoordinatorProtocol {
    // MARK: - ViewCoordinatorProtocol
    @Environment(ConfigurationViewModel.self) var configuration
    @EnvironmentObject var parentCoordinator: RouterViewModel
    @StateObject var coordinator = RouterViewModel()
    var presentationStyle: ViewPresentationStyle

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss
    let model: EventLogDetailsModel

    // MARK: - Body & View
    var body: some View {
        buildScreen(.eventLogDetails(model: model), presentationStyle: presentationStyle)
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
        var registry = ScreenBuilderRegistry()
        registry.register { screen, style in
            guard case .eventLogDetails(let model) = screen else { return nil }
            return AnyView(EventLogDetailsView(dependencies: .init(
                model: model,
                onPerformDisplayEntityDetails: { model in
                    coordinator.coverLink = .eventDetails(model: .init(event: model))
                },
                onPerformRouteBack: {
                    switch style {
                    case .notApplied:
                        ()
                    case .navigation:
                        parentCoordinator.navigateBack()
                    case .sheet:
                        parentCoordinator.sheetLink = nil
                    case .fullScreenCover:
                        coordinator.coverLink = nil
                        parentCoordinator.coverLink = nil
                        dismiss()
                    }
                },
                dataBaseRepository: configuration.dataBaseRepository,
                presentationStyle: style
            )))
        }
        registry.register(ScreenBuilderRegistry.makeEventDetailsFactory(
            configuration: configuration, parentCoordinator: parentCoordinator))
        return registry
    }
}

//
// MARK: - View
//

struct EventLogDetailsView: View, ViewProtocol {
    // MARK: - ViewProtocol
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.analyticsManager) private var analyticsManager
    @State var viewModel: EventLogDetailsViewModel
    public init(dependencies: EventLogDetailsViewModel.Dependencies) {
        DevTools.Log.debug(.viewInit("\(Self.self)"), .view)
        _viewModel = State(initialValue: .init(dependencies: dependencies))
        self.onPerformRouteBack = dependencies.onPerformRouteBack
        self.onPerformDisplayEntityDetails = dependencies.onPerformDisplayEntityDetails
    }

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss
    private let onPerformDisplayEntityDetails: ((Model.TrackedEntity) -> Void)?
    private let onPerformRouteBack: () -> Void
    private let cancelBag: CancelBag = .init()
    private let minDelta: Double = 0.005
    @StateObject var locationViewModel: Common.SharedLocationManagerViewModel = .shared
    @State var onEdit: Bool = false
    @State var eventDateCopy = Date()
    @State var noteCopy = ""
    @State var addressCopy = ""
    @State private var isFetchingAddress = false // Never put the placeholder on addressCopy: it would be saved
    @State var mapRegion: MKCoordinateRegion?
    @State var latitudeDelta: Double = 0

    // MARK: - Body & View
    var body: some View {
        content
            .baseScreen(
                sender: "\(Self.self)",
                appScreen: .eventLogDetails(model: .init(trackedLog: .random)),
                viewModel: viewModel,
                navigationViewModel: .custom(onBackButtonTap: {
                    onPerformRouteBack()
                }, title: "\(AppConstants.entityOccurrenceSingle) details".localizedMissing)).onAppear {
                viewModel.send(.didAppear)
            }.onDisappear {
                viewModel.send(.didDisappear)
            }
    }

    var content: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 0) {
                    headerView
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                    recordDateView
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                    EditableTitleAndValueView(
                        title: "Note".localizedMissing,
                        placeholder: "Add a note".localizedMissing,
                        onEdit: $onEdit,
                        originalValue: !viewModel.note.isEmpty ? viewModel.note : "No note yet".localizedMissing,
                        changedValue: $noteCopy,
                        accessibility: .txtNote)
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                    mapView
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                    EditView(
                        onEdit: $onEdit,
                        onConfirmEdit: onConfirmEdit,
                        onCancelEdit: onCancelEdit)
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                    routeToEntityDetailsView
                    Spacer()
                    deleteView
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                }
                .animation(.default, value: onEdit)
                .animation(.default, value: addressCopy)
            }
            if viewModel.confirmationSheetType != nil {
                confirmationSheet
            }
            TipView(tip: $viewModel.tip)
        }.onChange(of: viewModel.eventDate) { _, _ in
            updateStateCopyWithViewModelCurrentState()
        }.onChange(of: viewModel.note) { _, _ in
            updateStateCopyWithViewModelCurrentState()
        }.onChange(of: viewModel.address) { _, _ in
            updateStateCopyWithViewModelCurrentState()
        }.onAppear {
            updateStateCopyWithViewModelCurrentState()
        }.paddingHorizontal(SizeNames.defaultMarginSmall)
            .padding(.top)
    }
}

//
// MARK: Confirmation Sheet View & UserMessage View
//

extension EventLogDetailsView {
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
                    viewModel.send(.delete(confirmed: true))
                    Common_Utils.delay(Common.Constants.defaultAnimationsTime * 2) {
                        dismiss()
                    }
                }
            })
    }
}

//
// MARK: - Auxiliar Views
//

extension EventLogDetailsView {
    @ViewBuilder
    var headerView: some View {
        Header(text: "\(AppConstants.entityOccurrenceSingle) details".localizedMissing, hasCloseButton: true) {
            dismiss()
        }
        SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
        Divider()
    }

    @ViewBuilder
    var mapView: some View {
        let distance = (minDelta - latitudeDelta) * 1000
        if !viewModel.mapItems.isEmpty {
            GenericMapView(
                items: $viewModel.mapItems,
                displayGrid: $onEdit,
                onRegionChanged: { value in
                    mapRegion = value
                    latitudeDelta = abs(value.latitudeMax - value.latitudeMin)
                    if onEdit {
                        if latitudeDelta < minDelta {
                            isFetchingAddress = true
                            Common.ExecutionControlManager.debounce(1.5, operationId: "fetch_address") {
                                Common.LocationUtils.getAddressFrom(
                                    latitude: value.center.latitude,
                                    longitude: value.center.longitude) { address in
                                        isFetchingAddress = false
                                        // The answer can arrive after the edit was confirmed or cancelled
                                        if onEdit, !address.addressMin.isEmpty, addressCopy != address.addressMin {
                                            addressCopy = address.addressMax
                                        }
                                    }
                            }
                        }
                    }
                })
                .frame(height: screenWidth - (2 * SizeNames.defaultMargin))
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            if onEdit, distance < 0 {
                HStack(spacing: 0) {
                    Spacer()
                    Text("Zoom in on map till this number %d reaches 0, to choose new address".localizedFormat(Int(abs(distance))))
                        .textColor(ColorSemantic.labelSecondary.color)
                        .fontSemantic(FontSemantic.footnote)
                        .multilineTextAlignment(.trailing)
                        .padding(SizeNames.size_1.cgFloat)
                        .modifier(AnimatedBackground(
                            color1: ColorSemantic.primary.color,
                            color2: ColorSemantic.primary.color,
                            duration: 3))
                }
            }
            SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
            TitleAndValueView(
                title: "Address".localizedMissing,
                value: isFetchingAddress && onEdit ? "Fetching address for location...".localizedMissing : addressCopy,
                style: .vertical1)
                .padding(SizeNames.size_1.cgFloat)
        } else {
            EmptyView()
        }
    }

    @ViewBuilder
    var recordDateView: some View {
        Group {
            if !onEdit {
                TitleAndValueView(
                    title: "Record Date".localizedMissing,
                    value: viewModel.eventDate.dateMediumTimeShort,
                    style: .vertical1)
            } else {
                VStack(spacing: SizeNames.defaultMarginSmall) {
                    HStack(spacing: 0) {
                        Text("Record Date".localizedMissing)
                            .textColor(ColorSemantic.labelPrimary.color)
                            .fontSemantic(.bodyBold)
                        Spacer()
                    }
                    HStack(spacing: 0) {
                        Text("Date".localizedMissing)
                            .textColor(ColorSemantic.labelPrimary.color)
                            .fontSemantic(.body)
                        Spacer()
                        DatePicker(
                            "",
                            selection: $eventDateCopy,
                            displayedComponents: .date)
                            .datePickerStyle(.compact)
                    }
                    HStack(spacing: 0) {
                        Text("Time".localizedMissing)
                            .textColor(ColorSemantic.labelPrimary.color)
                            .fontSemantic(.body)
                        Spacer()
                        DatePicker(
                            "",
                            selection: $eventDateCopy,
                            displayedComponents: .hourAndMinute)
                            .datePickerStyle(.compact)
                    }
                }
            }
        }
    }

    @ViewBuilder
    var routeToEntityDetailsView: some View {
        if !onEdit, let onPerformDisplayEntityDetails = onPerformDisplayEntityDetails {
            TextButton(
                onClick: {
                    analyticsManager.handleButtonClickEvent(
                        buttonType: .primary,
                        label: "RouteToEntity",
                        sender: "\(Self.self)",
                        properties: [:])
                    if let cascadeEntity = viewModel.trackedLog?.cascadeEntity {
                        onPerformDisplayEntityDetails(cascadeEntity)
                    }
                },
                text: "\(AppConstants.entityNameSingle) details".localizedMissing,
                alignment: .center,
                style: .secondary,
                background: .primary,
                accessibility: .detailsButton)
        }
    }

    @ViewBuilder
    var deleteView: some View {
        if !onEdit {
            TextButton(
                onClick: {
                    analyticsManager.handleButtonClickEvent(
                        buttonType: .primary,
                        label: "Delete",
                        sender: "\(Self.self)",
                        properties: [:])
                    viewModel.send(.delete(confirmed: false))
                },
                text: "Delete".localizedMissing,
                alignment: .center,
                style: .textOnly,
                background: .danger,
                accessibility: .deleteButton)
        }
    }
}

//
// MARK: - Auxiliar
//
fileprivate extension EventLogDetailsView {
    func updateStateCopyWithViewModelCurrentState() {
        if viewModel.eventDate != eventDateCopy {
            eventDateCopy = viewModel.eventDate
        }
        if viewModel.note != noteCopy {
            noteCopy = viewModel.note
        }
        if viewModel.address != addressCopy {
            addressCopy = viewModel.address
        }
    }

    func onConfirmEdit() {
        viewModel.send(.userDidChangedLocation(
            address: addressCopy,
            latitude: mapRegion?.center.latitude ?? 0,
            longitude: mapRegion?.center.longitude ?? 0))
        viewModel.send(.userDidChangedDate(value: eventDateCopy))
        viewModel.send(.userDidChangedNote(value: noteCopy))
    }

    func onCancelEdit() {
        updateStateCopyWithViewModelCurrentState()
    }
}

//
// MARK: - Preview
//

#if canImport(SwiftUI) && DEBUG
#Preview {
    EventLogDetailsViewCoordinator(
        presentationStyle: .fullScreenCover, model: .init(trackedLog: .random))
        .environment(ConfigurationViewModel.defaultForPreviews)
        .environmentObject(RouterViewModel())
}
#endif
