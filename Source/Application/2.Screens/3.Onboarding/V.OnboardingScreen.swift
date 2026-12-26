//
//  OnboardingScreen.swift
//  HitHappens
//
//  Created by Ricardo Santos on 15/04/2024.
//

import SwiftUI
//
import DesignSystem
import Common
import DevTools

//
// MARK: - Coordinator
//
struct OnboardingViewCoordinator: View, ViewCoordinatorProtocol {
    // MARK: - ViewCoordinatorProtocol
    @Environment(ConfigurationViewModel.self) var configuration
    @EnvironmentObject var parentCoordinator: RouterViewModel
    @StateObject var coordinator = RouterViewModel()
    var presentationStyle: ViewPresentationStyle

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss
    let haveNavigationStack: Bool
    let model: OnboardingModel
    let onCompletion: (String) -> Void
    // MARK: - Body & View
    var body: some View {
        if haveNavigationStack {
            NavigationStack(path: $coordinator.navPath) {
                buildScreen(.onboarding(model: model), presentationStyle: .notApplied)
                    .navigationDestination(for: AppScreen.self, destination: { screen in
                        buildScreen(screen, presentationStyle: .fullScreenCover)
                    })
                    .sheet(item: $coordinator.sheetLink) { screen in
                        buildScreen(screen, presentationStyle: .sheet)
                    }
                    .fullScreenCover(item: $coordinator.coverLink) { screen in
                        buildScreen(screen, presentationStyle: .fullScreenCover)
                    }
            }
        } else {
            buildScreen(.onboarding(model: model), presentationStyle: .notApplied)
                .sheet(item: $coordinator.sheetLink) { screen in
                    buildScreen(screen, presentationStyle: .sheet)
                }
                .fullScreenCover(item: $coordinator.coverLink) { screen in
                    buildScreen(screen, presentationStyle: .fullScreenCover)
                }
        }
    }

    var screenRegistry: ScreenBuilderRegistry {
        let onCompletion = onCompletion
        let configuration = configuration
        var registry = ScreenBuilderRegistry()
        registry.register { screen, _ in
            guard case .onboarding(let model) = screen else { return nil }
            return AnyView(OnboardingView(dependencies: .init(
                model: model,
                onCompletion: onCompletion,
                appConfigService: configuration.appConfigService
            )))
        }
        return registry
    }
}

struct OnboardingView: View {
    // MARK: - ViewProtocol
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.analyticsManager) private var analyticsManager
    @State var viewModel: OnboardingViewModel
    let onCompletion: (String) -> Void
    public init(dependencies: OnboardingViewModel.Dependencies) {
        DevTools.Log.debug(.viewInit("\(Self.self)"), .view)
        _viewModel = State(initialValue: .init(dependencies: dependencies))
        self.onCompletion = dependencies.onCompletion
    }

    // MARK: - Usage/Auxiliar Attributes
    @Environment(\.dismiss) var dismiss
    private let cancelBag: CancelBag = .init()
    @State private var selectedTab = 0

    var isLastPage: Bool {
        selectedTab == (viewModel.onboardingModel.count - 1)
    }

    var buttonText: String {
        isLastPage ? "Get Started".localizedMissing : "Next".localizedMissing
    }

    // MARK: - Views

    var body: some View {
        content
            .baseScreen(
                sender: "\(Self.self)",
                appScreen: .onboarding(model: .init()),
                viewModel: viewModel,
                ignoresSafeArea: true).onAppear {
            viewModel.send(action: .didAppear)
        }.onDisappear {
            viewModel.send(action: .didDisappear)
        }
    }

    var content: some View {
        VStack(spacing: 0) {
            if !viewModel.loaded {
                EmptyView()
            } else {
                pageView
                SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                pageIndicator
                SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                TextButton(
                    onClick: onNextButtonPressed,
                    text: buttonText,
                    accessibility: .fwdButton
                )
                .paddingHorizontal(SizeNames.defaultMargin)
                TextButton(
                    onClick: onSkipButtonPressed,
                    text: "Skip".localizedMissing,
                    style: .textOnly,
                    accessibility: .skipButton
                )
                .paddingHorizontal(SizeNames.defaultMargin)
                // Kept in the layout on the last page (just invisible) so the
                // buttons don't jump when the label changes to "Get Started".
                .opacity(isLastPage ? 0 : 1)
                .disabled(isLastPage)
                SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMargin)
            }
        }.animation(.default, value: viewModel.loaded)
    }
}

//
// MARK: - Auxiliar Views
//
fileprivate extension OnboardingView {
    var pageIndicator: some View {
        HStack(spacing: SizeNames.defaultMarginSmall / 2) {
            ForEach(0..<viewModel.onboardingModel.count, id: \.self) { index in
                Circle()
                    .fill(index == selectedTab
                        ? ColorSemantic.primary.color
                        : ColorSemantic.labelSecondary.color.opacity(0.35))
                    .frame(width: 8, height: 8)
                    .onTapGesture {
                        withAnimation {
                            selectedTab = index
                        }
                    }
            }
        }
        .animation(.default, value: selectedTab)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page %d of %d".localizedFormat(selectedTab + 1, viewModel.onboardingModel.count))
    }

    var pageView: some View {
        TabView(selection: $selectedTab) {
            ForEach(0..<viewModel.onboardingModel.count, id: \.self) { index in
                VStack(spacing: 0) {
                    if let uiImage = viewModel.onboardingModel.safeItem(at: index)?.image {
                        Image(uiImage: uiImage)
                            .resizable()
                            .cornerRadius2(SizeNames.cornerRadius)
                            .shadow(radius: SizeNames.shadowRadiusRegular)
                            .scaledToFit()
                            .doIf(index == 0, transform: {
                                $0.frame(width: screenWidth - 4 * SizeNames.defaultMargin)
                            })
                            .doIf(index > 0, transform: {
                                $0.frame(width: screenWidth - 2 * SizeNames.defaultMargin)
                            })
                            .padding()
                    }
                    if let text = viewModel.onboardingModel.safeItem(at: index)?.text {
                        Text(text)
                            .textColor(ColorSemantic.labelPrimary.color)
                            .fontSemantic(.callout)
                            .paddingHorizontal(SizeNames.defaultMargin)
                    }

                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                    Divider()
                    SwiftUIUtils.FixedVerticalSpacer(height: SizeNames.defaultMarginSmall)
                }
            }
        }
        .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
    }
}

//
// MARK: - Private
//
fileprivate extension OnboardingView {
    private func onSkipButtonPressed() {
        analyticsManager.handleButtonClickEvent(
            buttonType: .secondary,
            label: "Skip",
            sender: "\(Self.self)",
            properties: [:]
        )
        onCompletion(#function)
    }

    private func onNextButtonPressed() {
        analyticsManager.handleButtonClickEvent(
            buttonType: .primary,
            label: selectedTab == (viewModel.onboardingModel.count - 1) ? "GetStarted" : "Next",
            sender: "\(Self.self)",
            properties: [:]
        )
        if selectedTab < (viewModel.onboardingModel.count - 1) {
            withAnimation {
                selectedTab += 1
            }
        } else {
            onCompletion(#function)
        }
    }
}

//
// MARK: - Preview
//

#if canImport(SwiftUI) && DEBUG
#Preview {
    OnboardingViewCoordinator(presentationStyle: .notApplied, haveNavigationStack: true, model: .init(), onCompletion: { _ in })
        .environment(ConfigurationViewModel.defaultForPreviews)
        .environmentObject(RouterViewModel())
}
#endif
