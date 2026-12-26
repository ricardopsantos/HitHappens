//
//  Created by Ricardo Santos on 26/12/2026.
//

import XCTest
//
@testable import Common

final class CodableCacheManagerCoreData_Tests: XCTestCase {
    private let cache = Common.CacheManagerForCodableCoreDataRepository.shared

    func test_asyncStore_replacesAnExpiredRecord() async {
        let key = UUID().uuidString
        await cache.aSyncStore("old", key: key, params: [], timeToLiveMinutes: -1)
        await cache.aSyncStore("new", key: key, params: [], timeToLiveMinutes: 60)
        let cached = await cache.aSyncRetrieve(String.self, key: key, params: [])
        XCTAssertEqual(cached?.model, "new")
        let count = await cache.aSyncAllCachedKeys().filter { $0.0.contains(key) }.count
        XCTAssertEqual(count, 1, "Storing must replace, not pile up")
    }

    @MainActor func test_syncStore_replacesAnExpiredRecord() {
        let key = UUID().uuidString
        cache.syncStore("old", key: key, params: [], timeToLiveMinutes: -1)
        cache.syncStore("new", key: key, params: [], timeToLiveMinutes: 60)
        XCTAssertEqual(cache.syncRetrieve(String.self, key: key, params: [])?.model, "new")
        XCTAssertEqual(cache.syncAllCachedKeys().filter { $0.0.contains(key) }.count, 1)
    }
}
