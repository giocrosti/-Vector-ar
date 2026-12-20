import AVFoundation
import simd
import VectorARCore

@MainActor
final class GameAudio {
    private let preferences = GamePreferences.shared
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var buffers: [SoundCue: AVAudioPCMBuffer] = [:]
    private var engine: AVAudioEngine?
    private var environment: AVAudioEnvironmentNode?
    private var ambient: AVAudioPlayerNode?
    private var voices: [AVAudioPlayerNode] = []
    private var nextVoice = 0
    private var sessionActive = false
    private var listener = SIMD3<Float>.zero
    private var forward = SIMD3<Float>(0, 0, -1)

    func start() {
        guard preferences.audioEnabled else { return }
        if let engine {
            if !engine.isRunning { try? engine.start() }
            if engine.isRunning { ambient?.play() }
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            sessionActive = true
            let newEngine = AVAudioEngine()
            let newEnvironment = AVAudioEnvironmentNode()
            newEngine.attach(newEnvironment)
            newEngine.connect(newEnvironment, to: newEngine.mainMixerNode, format: nil)
            let nodes = (0..<14).map { _ in AVAudioPlayerNode() }
            for node in nodes {
                newEngine.attach(node)
                newEngine.connect(node, to: newEnvironment, format: format)
                node.renderingAlgorithm = preferences.spatialAudioEnabled ? .auto : .equalPowerPanning
            }
            let background = AVAudioPlayerNode()
            newEngine.attach(background)
            newEngine.connect(background, to: newEngine.mainMixerNode, format: format)
            if buffers.isEmpty {
                for cue in SoundCue.allCases { buffers[cue] = makeBuffer(cue) }
            }
            newEngine.prepare()
            try newEngine.start()
            engine = newEngine
            environment = newEnvironment
            voices = nodes
            ambient = background
            if let buffer = buffers[.ambient] {
                background.volume = Float(preferences.ambientVolume)
                background.scheduleBuffer(buffer, at: nil, options: .loops)
                background.play()
            }
        } catch {
            stop()
        }
    }

    func updateListener(_ transform: simd_float4x4) {
        let p = transform.columns.3
        let z = transform.columns.2
        let y = transform.columns.1
        listener = SIMD3(p.x, p.y, p.z)
        forward = SIMD3(-z.x, -z.y, -z.z)
        environment?.listenerPosition = AVAudio3DPoint(x: p.x, y: p.y, z: p.z)
        environment?.listenerVectorOrientation = AVAudio3DVectorOrientation(
            forward: AVAudio3DVector(x: -z.x, y: -z.y, z: -z.z),
            up: AVAudio3DVector(x: y.x, y: y.y, z: y.z)
        )
        ambient?.volume = Float(preferences.ambientVolume)
    }

    func play(_ cue: SoundCue, at position: SIMD3<Float>? = nil) {
        guard preferences.audioEnabled, engine?.isRunning == true,
              let buffer = buffers[cue], !voices.isEmpty else { return }
        let node = voices[nextVoice]
        nextVoice = (nextVoice + 1) % voices.count
        let centered = listener + forward * 0.25
        let source = preferences.spatialAudioEnabled ? position ?? centered : centered
        node.stop()
        node.position = AVAudio3DPoint(x: source.x, y: source.y, z: source.z)
        node.renderingAlgorithm = preferences.spatialAudioEnabled && DevicePerformance.tuning(for: preferences.graphicsProfile).preferredFPS == 60 ? .auto : .equalPowerPanning
        node.volume = Float(preferences.effectsVolume)
        node.scheduleBuffer(buffer)
        node.play()
    }

    func pause() {
        for voice in voices { voice.stop() }
        ambient?.pause()
        engine?.pause()
    }

    func stop() {
        for voice in voices { voice.stop() }
        ambient?.stop()
        engine?.stop()
        voices.removeAll()
        ambient = nil
        environment = nil
        engine = nil
        if sessionActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            sessionActive = false
        }
    }

    private func makeBuffer(_ cue: SoundCue) -> AVAudioPCMBuffer? {
        let samples = SoundDesign.samples(for: cue)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        for index in samples.indices { channel[index] = samples[index] }
        return buffer
    }
}
