struct DroneEnvironmentObservation: Sendable {
    let available: Bool
    let currentClear: Bool
    let motionClear: Bool
    let lineOfSight: Bool
}
