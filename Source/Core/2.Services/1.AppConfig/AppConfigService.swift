//
//  AppConfigService.swift
//  HitHappens
//
//  Created by Ricardo Santos on 15/04/2024.
//

import Foundation
//
import Domain
import Common
import DevTools

public class AppConfigService {
    // private let cacheManager = Common.CacheManagerForCodableUserDefaultsRepository.shared
    private let cacheManager = Common.CacheManagerForCodableCoreDataRepository.shared
    public let webAPI: NetworkManagerProtocol
    public let dataBaseRepository: DataBaseRepositoryProtocol
    public init(webAPI: NetworkManagerProtocol, dataBaseRepository: DataBaseRepositoryProtocol) {
        self.webAPI = webAPI
        self.dataBaseRepository = dataBaseRepository
    }
}

extension AppConfigService: AppConfigServiceProtocol {
    public func requestAppConfig(_ request: ModelDto.AppConfigRequest, cachePolicy: ServiceCachePolicy) async throws -> ModelDto.AppConfigResponse {
        let cacheKey = "\(#function)"
        let cacheParams: [any Hashable] = [request.param]
        let responseType = ModelDto.AppConfigResponse.self

        if cachePolicy == .cacheElseLoad, let cached = await cacheManager.aSyncRetrieve(responseType, key: cacheKey, params: cacheParams) {
            DevTools.Log.debug(.log("Returned cache for \(#function)"), .business)
            return cached.model
        }

        guard DevTools.existsInternetConnection else {
            await seedDefaultEventsIfNeeded(ModelDto.AppConfigResponse.mock?.hitHappens.defaultEvents ?? [])
            throw AppErrors.noInternet
        }

        let result: ModelDto.AppConfigResponse
        do {
            result = try await webAPI.requestAsync(.getAppConfiguration(request))
        } catch {
            await seedDefaultEventsIfNeeded(ModelDto.AppConfigResponse.mock?.hitHappens.defaultEvents ?? [])
            throw error
        }
        await seedDefaultEventsIfNeeded(result.hitHappens.defaultEvents)

        await cacheManager.aSyncStore(result, key: cacheKey, params: cacheParams, timeToLiveMinutes: 60 * 24)

        return result
    }
}

public extension AppConfigService {
    /// First login! Store default events. When they can't be fetched, the ones included in the app are used.
    @MainActor
    func seedDefaultEventsIfNeeded(
        _ defaultEvents: [Model.TrackedEntity],
        numberOfLogins: Int = Common.UserDefaultsManager.numberOfLogins
    ) {
        guard numberOfLogins == 1, dataBaseRepository.trackedEntityCount(favorite: nil, archived: nil) == 0 else {
            return
        }
        defaultEvents.forEach { some in
            var entity = some
            entity.cascadeEvents = (some.cascadeEvents ?? []).map { item in
                var event = item
                event.recordDate = Date().add(days: -Int.random(in: 0...30)) // Store with a close date
                return event
            }
            dataBaseRepository.trackedEntityInsert(trackedEntity: entity)
        }
    }
}
