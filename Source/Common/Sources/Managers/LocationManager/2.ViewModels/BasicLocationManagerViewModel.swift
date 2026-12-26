//
//  BasicLocationManagerViewModel.swift
//  Common
//
//  Created by Ricardo Santos on 28/08/2024.
//

import Foundation
import CoreLocation

//
// MARK: - BasicLocationManagerViewModel
//

public extension Common {
    final class BasicLocationManagerViewModel: NSObject, ObservableObject, LocationManagerViewModelProtocol {
        @PWThreadSafe private var senders = LocationSenders()

        private let locationManager = CLLocationManager()
        override public init() {
            super.init()
            locationManager.delegate = self
            locationManager.desiredAccuracy = kCLLocationAccuracyBest
            locationManager.requestWhenInUseAuthorization()
        }

        //
        // MARK: - LocationManagerViewModelProtocol
        //
        @Published public var coordinates: LocationUtils.Coordinate?
        public static var lastKnowLocation: (
            coordinate: LocationUtils.Coordinate,
            date: Date
        )?
        public func stop(sender: String) {
            senders.stop(sender)
            let using = senders.active
            if using.isEmpty {
                Common_Logs.debug("\(Self.self) stoped")
                SharedLocationManager.shared.stopUpdatingLocation()
            } else {
                Common_Logs.debug("\(Self.self) stop by [\(sender)] ignored. On use by \(using)")
            }
        }

        public func start(sender: String) {
            Common_Logs.debug("\(Self.self) started")
            senders.start(sender)
            locationManager.startUpdatingLocation()
        }
    }
}

//
// MARK: - CLLocationManagerDelegate
//

extension Common.BasicLocationManagerViewModel: CLLocationManagerDelegate {
    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        coordinates = .init(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        if let coordinates = coordinates {
            Common.BasicLocationManagerViewModel.lastKnowLocation = (coordinates, Date())
        }
    }
}
