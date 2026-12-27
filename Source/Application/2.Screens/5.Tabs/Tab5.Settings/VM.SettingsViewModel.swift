//
//  SettingsViewModel.swift
//  HitHappens
//
//  Created by Ricardo Santos on 03/01/24.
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

struct SettingsModel: Equatable, Hashable, Sendable {
    let some: Bool
    init(some: Bool = false) {
        self.some = some
    }
}

//
// MARK: - ViewModel (Extensions)
//

extension SettingsViewModel {
    enum ExportFormat: String {
        case csv
        case json
    }

    enum Actions {
        case didAppear
        case didDisappear
        case shouldDisplayOnboarding
        case fetchAppVersion
        case export(ExportFormat)
        case restore(from: Result<URL, Error>)
    }

    struct Dependencies {
        let model: SettingsModel
        let onShouldDisplayPublicCode: (String) -> Void
        let appConfigService: AppConfigServiceProtocol
        let nonSecureAppPreferences: NonSecureAppPreferencesProtocol
        let cloudKitService: CloudKitServiceProtocol
        let dataBaseRepository: DataBaseRepositoryProtocol
    }
}

@Observable
class SettingsViewModel: BaseViewModel {
    // MARK: - View Usage Attributes
    private var cancelBag = CancelBag()
    var supportEmail: String = ""
    var publicCodeURL: String = ""
    var appVersionInfo: String = ""
    var exportedFile: ShareSheet.File?
    private var appVersion: Model.AppVersion?
    private var nonSecureAppPreferences: NonSecureAppPreferencesProtocol?
    private var cloudKitService: CloudKitServiceProtocol?
    private var appConfigService: AppConfigServiceProtocol?
    private let dataBaseRepository: DataBaseRepositoryProtocol
    public init(dependencies: Dependencies) {
        self.nonSecureAppPreferences = dependencies.nonSecureAppPreferences
        self.appConfigService = dependencies.appConfigService
        self.cloudKitService = dependencies.cloudKitService
        self.dataBaseRepository = dependencies.dataBaseRepository
        super.init()
    }

    func send(action: Actions) {
        switch action {
        case .didAppear:
            send(action: .fetchAppVersion)
            Task { [weak self] in
                guard let self = self else { return }
                loadingModel = .loading(message: "")
                do {
                    let appConfigService = try await appConfigService?.requestAppConfig(
                        .init(),
                        cachePolicy: .cacheElseLoad
                    )
                    supportEmail = appConfigService?.hitHappens.supportEmailEncrypted.decrypted ?? ""
                    publicCodeURL = appConfigService?.hitHappens.publicCodeURL ?? ""
                } catch {
                    handle(error: error, sender: "\(action)")
                }
                loadingModel = .notLoading
            }

        case .didDisappear: ()
        case .shouldDisplayOnboarding:
            nonSecureAppPreferences?.isOnboardingCompleted = false // Will trigger onboarding
        case .export(let format):
            Task { [weak self] in
                await self?.export(format)
            }
        case .restore(from: let result):
            restore(from: result)
        case .fetchAppVersion:
            Task { [weak self] in
                guard let self = self else { return }
                let version = await cloudKitService?.fetchAppVersion()
                guard let version = version else { return }
                let appVersion = Common.AppInfo.version.split(by: " ").first?.description ?? ""
                let result = self.compareVersions(appVersion, version.storeVersion)
                switch result {
                case .orderedAscending:
                    appVersionInfo = "!! Your app needs to be updated !!".localizedMissing
                case .orderedDescending:
                    appVersionInfo = ""
                case .orderedSame:
                    appVersionInfo = "" // Update
                }
                self.appVersion = version
            }
        }
    }
}

extension SettingsViewModel {
    func export(_ format: ExportFormat) async {
        let trackers = await dataBaseRepository.trackedEntityGetAll(favorite: nil, archived: nil, cascade: true)
        do {
            let data = switch format {
            case .csv: BackupManager.csv(trackers)
            case .json: try BackupManager.json(trackers)
            }
            let day = Date().formatted(.iso8601.year().month().day())
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("HitHappens-\(day).\(format.rawValue)")
            try data.write(to: url, options: .atomic)
            exportedFile = .init(url: url)
        } catch {
            handle(error: error, sender: "\(#function)")
        }
    }

    func restore(from result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            let restored = try BackupManager(repository: dataBaseRepository).restore(Data(contentsOf: url))
            alertModel = .init(
                type: .success,
                message: "Restored: %d trackers and %d events. What you already had was not changed.".localizedFormat(
                    restored.trackers, restored.events))
        } catch {
            handle(error: error, sender: "\(#function)")
        }
    }
}

private extension SettingsViewModel {
    func compareVersions(_ version1: String, _ version2: String) -> ComparisonResult {
        let components1 = version1.split(separator: ".").compactMap { Int($0) }
        let components2 = version2.split(separator: ".").compactMap { Int($0) }
        for (v1, v2) in zip(components1, components2) {
            if v1 < v2 {
                return .orderedAscending
            } else if v1 > v2 {
                return .orderedDescending
            }
        }

        if components1.count < components2.count {
            return .orderedAscending
        } else if components1.count > components2.count {
            return .orderedDescending
        }

        return .orderedSame
    }
}

//
// MARK: - Preview
//

#if canImport(SwiftUI) && DEBUG
#Preview {
    SettingsViewCoordinator(presentationStyle: .notApplied)
        .environment(ConfigurationViewModel.defaultForPreviews)
        .environmentObject(RouterViewModel())
}
#endif
