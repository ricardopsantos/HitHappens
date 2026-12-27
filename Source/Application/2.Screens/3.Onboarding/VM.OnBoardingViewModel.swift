//
//  OnBoardingViewModel.swift
//  HitHappens
//
//  Created by Ricardo Santos on 20/05/2024.
//

import Foundation
import SwiftUI
//
import Domain
import Common
import Core

//
// MARK: - Model
//

public struct OnboardingModel: Equatable, Hashable, Identifiable, Sendable {
    public var id: String { order.description }
    let text: String
    let image: UIImage
    let imageURL: String
    let order: Int
    public init(text: String = "", image: UIImage = UIImage(), order: Int = 0, imageURL: String = "") {
        self.text = text
        self.image = image
        self.order = order
        self.imageURL = imageURL
    }
}

//
// MARK: - ViewModel (Extensions)
//

extension OnboardingViewModel {
    enum Actions {
        case didAppear
        case didDisappear
        case fetchConfig
    }

    struct Dependencies {
        let model: OnboardingModel
        let onCompletion: (String) -> Void
        let appConfigService: AppConfigServiceProtocol
    }
}

@Observable
class OnboardingViewModel: BaseViewModel {
    // MARK: - Usage/Auxiliar Attributes
    private(set) var onboardingModel: [OnboardingModel] = []
    private(set) var pages: Int = -1
    private(set) var loaded: Bool = false
    private let appConfigService: AppConfigServiceProtocol?
    public init(dependencies: Dependencies) {
        self.appConfigService = dependencies.appConfigService
    }

    func send(action: Actions) {
        switch action {
        case .didAppear:
            Task { [weak self] in
                guard let self = self else { return }
                loadingModel = .loading(message: "")
                do {
                    if let appConfigService = try await appConfigService?.requestAppConfig(
                        .init(),
                        cachePolicy: .cacheElseLoad
                    ) {
                        handle(config: appConfigService)
                    } else {
                        handle(config: ModelDto.AppConfigResponse.mock)
                    }
                } catch {
                    handle(error: error, sender: "\(action)")
                    // e.g. first launch offline: without any page the user can not leave the screen
                    if !loaded {
                        display(pages: [], intro: ModelDto.AppConfigResponse.mock?.hitHappens.onboarding.intro ?? "")
                    }
                }
            }
        case .didDisappear: ()
        case .fetchConfig: () // Do something
        }
    }
}

//
// MARK: - Auxiliar
//

fileprivate extension OnboardingViewModel {
    func display(pages: [OnboardingModel], intro: String) {
        onboardingModel = [.init(text: intro, image: UIImage(named: "logo") ?? UIImage())] + pages
        loadingModel = .notLoading
        loaded = true
    }

    func handle(config: ModelDto.AppConfigResponse?) {
        guard let config = config else {
            loadingModel = .notLoading
            return
        }
        let intro = config.hitHappens.onboarding.intro
        let pages = config.hitHappens.onboarding.pages.count
        let imagesLightURL = config.hitHappens.onboarding.pages
            .map(\.imageLight)
        let imagesDarkURL = config.hitHappens.onboarding.pages
            .map(\.imageDark)
        var onboardingModelAcc: [OnboardingModel] = []
        var completedCount = 0
        let lock = NSLock()
        var imagesURL: [String] = []
        switch InterfaceStyleManager.appInterfaceStyle {
        case .light: imagesURL = imagesLightURL
        case .dark: imagesURL = imagesDarkURL
        }
        guard pages > 0 else {
            display(pages: [], intro: intro)
            return
        }
        imagesURL.forEach { url in
            CommonNetworking.ImageUtils.imageFrom(
                url: URL(string: url),
                caching: .none,
                downsample: .zero
            ) { [weak self] image, url in
                lock.lock()
                defer { lock.unlock() }
                if let image = image,
                   let page = config.hitHappens.onboarding.pages
                   .filter({ $0.imageLight == url || $0.imageDark == url })
                   .first {
                    onboardingModelAcc.append(.init(text: page.text, image: image, order: page.order))
                }
                // Count every completion (success or failure) so a failed/unmatched
                // image can never leave the onboarding screen stuck loading forever.
                completedCount += 1
                if completedCount == pages {
                    let sortedAcc = onboardingModelAcc.sorted(by: { $0.order < $1.order })
                    Common_Utils.executeInMainTread {
                        self?.display(pages: sortedAcc, intro: intro)
                    }
                }
            }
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
