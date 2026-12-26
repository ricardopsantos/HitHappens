//
//  RootView.swift
//  HitHappens
//
//  Created by Ricardo Santos on 15/04/2024.
//

import SwiftUI
//
import Common
import DevTools
import DesignSystem

//
// MARK: - Coordinator
//
struct RootViewCoordinator: View, ViewCoordinatorProtocol {
    // MARK: - ViewCoordinatorProtocol
    @Environment(ConfigurationViewModel.self) var configuration
    @EnvironmentObject var parentCoordinator: RouterViewModel
    @StateObject var coordinator = RouterViewModel()
    var presentationStyle: ViewPresentationStyle

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss

    // MARK: - Body & View
    var body: some View {
        buildScreen(.root, presentationStyle: .notApplied)
            .sheet(item: $coordinator.sheetLink) { screen in
                buildScreen(screen, presentationStyle: .sheet)
            }
            .fullScreenCover(item: $coordinator.coverLink) { screen in
                buildScreen(screen, presentationStyle: .fullScreenCover)
            }
    }

    var screenRegistry: ScreenBuilderRegistry {
        let configuration = configuration
        var registry = ScreenBuilderRegistry()
        registry.register { screen, _ in
            guard case .root = screen else { return nil }
            return AnyView(RootView(dependencies: .init(
                model: .init(isAppStartCompleted: false),
                nonSecureAppPreferences: configuration.nonSecureAppPreferences,
                dataBaseRepository: configuration.dataBaseRepository,
                cloudKitService: configuration.cloudKitService
            )))
        }
        return registry
    }
}

//
// MARK: - View
//
struct RootView: View, ViewProtocol {
    // MARK: - ViewProtocol
    @Environment(\.colorScheme) var colorScheme
    @State var viewModel: RootViewModel
    public init(dependencies: RootViewModel.Dependencies) {
        DevTools.Log.debug(.viewInit("\(Self.self)"), .view)
        _viewModel = State(initialValue: .init(dependencies: dependencies))
    }

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss

    // MARK: - Body & View
    var body: some View {
        content
    }

    @ViewBuilder
    var content: some View {
        if Common_Utils.onSimulator {
            // swiftlint:disable redundant_discardable_let
            let _ = Self._printChanges()
            // swiftlint:enable redundant_discardable_let
        }
        buildScreen(root)
    }

    /// Navigation Links — resolved via registry instead of a switch statement.
    private func buildScreen(_ appScreen: AppScreen) -> some View {
        let viewModel = viewModel
        var registry = ScreenBuilderRegistry()
        registry.register { screen, _ in
            guard case .splash = screen else { return nil }
            return AnyView(SplashViewCoordinator(presentationStyle: .fullScreenCover, onCompletion: {
                viewModel.send(action: .start)
            }))
        }
        registry.register { screen, _ in
            guard case .mainApp = screen else { return nil }
            return AnyView(MainTabViewCoordinator())
        }
        registry.register { screen, _ in
            guard case .onboarding = screen else { return nil }
            return AnyView(OnboardingViewCoordinator(
                presentationStyle: .fullScreenCover, haveNavigationStack: false,
                model: .init(),
                onCompletion: { _ in viewModel.send(action: .markOnboardingAsCompleted) }
            ))
        }
        return registry.build(appScreen, presentationStyle: .notApplied)
    }
}

//
// MARK: - Auxiliar Views
//
fileprivate extension RootView {}

//
// MARK: - Private
//
fileprivate extension RootView {
    /// Always calculated from the view model. It used to be a `@State` updated by `onChange`, and when the app start was
    /// completed before the view was observing it, there was no change to receive and the app stayed on the splash screen.
    var root: AppScreen {
        if !viewModel.isAppStartCompleted {
            .splash
        } else if !viewModel.isOnboardingCompleted {
            .onboarding(model: .init())
        } else {
            .mainApp
        }
    }
}

//
// MARK: - Preview
//

#if canImport(SwiftUI) && DEBUG
#Preview {
    RootViewCoordinator(presentationStyle: .fullScreenCover)
        .environment(ConfigurationViewModel.defaultForPreviews)
        .environmentObject(RouterViewModel())
}
#endif
