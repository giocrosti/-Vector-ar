import ARKit
import VectorARCore

struct ScanSnapshot: Encodable, Sendable {
    var tracking = "Avvio"
    var instruction = "Tieni fermo l’iPhone e inquadra l’ambiente."
    var hardwareSupported = false
    var isTrackingNormal = false
    var isReady = false
    var anchorCount = 0
    var triangleCount = 0
    var freeVolume = 0.0
    var coverage = 0.0
    var fps = 0.0
    var frameTimeMS = 0.0
    var thermalState = "In attesa"
    var capabilities: [String] = []
    var errorMessage: String?
    var barrierCount = 0
    var surfaces: [String] = []
    var arenaRadius: Float = 3
    var boundaryWarning = false
    var unobservedSectors: [String] = []
    var canSaveEnvironment = false
    var hasSavedEnvironment = false
    var freeCells = 0
    var occupiedCells = 0
    var totalCells = 0

    var safety: ArenaSafety {
        ArenaSafety(trackingNormal: isTrackingNormal, scanReady: isReady, nearBoundary: boundaryWarning)
    }

    mutating func suspend(_ state: String, _ guidance: String) {
        tracking = state
        instruction = guidance
        isTrackingNormal = false
        isReady = false
        canSaveEnvironment = false
        boundaryWarning = false
        fps = 0
        frameTimeMS = 0
    }
}

struct ScanCapabilities {
    private let tracking = ARWorldTrackingConfiguration.isSupported
    private let mesh = ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    private let classified = ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)
    private let depth = ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
    private let smoothed = ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth)

    var supported: Bool { tracking && (classified || mesh) && (depth || smoothed) }

    var labels: [String] {
        var result: [String] = []
        if tracking { result += ["Tracking 3D", "Piani orizzontali", "Piani verticali"] }
        if mesh { result.append("Mesh LiDAR") }
        if classified { result.append("Mesh classificata") }
        if depth { result.append("Profondità") }
        if smoothed { result.append("Profondità filtrata") }
        return result
    }

    func configuration() -> ARWorldTrackingConfiguration {
        let config = ARWorldTrackingConfiguration()
        config.sceneReconstruction = classified ? .meshWithClassification : .mesh
        // On iOS 18 these plane options are part of world tracking, without separate probes.
        config.planeDetection = [.horizontal, .vertical]
        if depth { config.frameSemantics.insert(.sceneDepth) }
        if smoothed && ARWorldTrackingConfiguration.supportsFrameSemantics(
            config.frameSemantics.union(.smoothedSceneDepth)
        ) {
            config.frameSemantics.insert(.smoothedSceneDepth)
        }
        return config
    }
}
