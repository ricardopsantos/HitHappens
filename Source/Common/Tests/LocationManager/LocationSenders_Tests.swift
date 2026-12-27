//
//  Created by Ricardo Santos on 26/12/2026.
//

import XCTest
//
@testable import Common

final class LocationSenders_Tests: XCTestCase {
    func test_senderThatRestartsIsActiveAgain() {
        var senders = Common.LocationSenders()
        senders.start("Favorites")
        senders.stop("Favorites")
        senders.start("Favorites")
        senders.start("Map")
        senders.stop("Map")
        XCTAssertEqual(senders.active, ["Favorites"], "Closing the map must not stop the location for Favorites")
    }
}
