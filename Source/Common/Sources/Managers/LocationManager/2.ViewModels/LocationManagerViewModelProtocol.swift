//
//  LocationManagerViewModelProtocol.swift
//  Common
//
//  Created by Ricardo Santos on 28/08/2024.
//

import Foundation

public protocol LocationManagerViewModelProtocol {
    var coordinates: Common.LocationUtils.Coordinate? { get set }
    static var lastKnowLocation: (coordinate: Common.LocationUtils.Coordinate, date: Date)? { get set }
    func start(sender: String)
    func stop(sender: String)
}

public extension Common {
    /// Who is using the location at the moment. Updates can only stop when nobody is.
    struct LocationSenders {
        public private(set) var active: Set<String> = []
        public init() {}
        public mutating func start(_ sender: String) { active.insert(sender) }
        public mutating func stop(_ sender: String) { active.remove(sender) }
    }
}
