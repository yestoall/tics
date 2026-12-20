//· AudioEngine ·
// Reproduce los fragmentos con AVAudioEngine. Hay 16 reproductores que se turnan:
// al teclear rápido, cada tecla suena en uno distinto y no corta a la anterior.
// Los clics del ratón usan los mismos reproductores. Qué suena con cada cosa lo dice CurrentSounds.

import AVFoundation
import os

@MainActor
final class AudioEngine {
    static let playerCount = 16

    let format: AVAudioFormat
    /// Las copias de los sonidos propios de las teclas cambiadas
    let customSounds: CustomSoundStore

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    /// Lo que suena ahora: el motor solo lo programa
    private var sounds: CurrentSounds
    /// El tono, el volumen y el timbre de cada sonido del ratón: al cambiarlos, se rehacen los clics
    var mouseSettings: MouseSettings {
        get { sounds.mouseSettings }
        set { sounds.mouseSettings = newValue }
    }
    private var configurationObserver: (any NSObjectProtocol)?
    private let log = Logger(subsystem: "com.yestoall.tics", category: "AudioEngine")

    /// El volumen elegido. Lo que suena es eso por `duckLevel`
    var volume: Float = 1 {
        didSet { applyVolume() }
    }

    //- Más bajo con otro audio -

    /// La parte del volumen que queda mientras suena otra app
    static let duckedLevel: Float = 0.4
    /// 1 normalmente; baja hasta `duckedLevel` con otro audio y vuelve, con un fundido
    private var duckLevel: Float = 1
    /// Hacia dónde va el fundido: la misma orden dos veces seguidas no lo vuelve a empezar
    private var duckTarget: Float = 1
    private var duckFade: Task<Void, Never>?

    /// Baja o vuelve a su volumen en unos 300 ms: de golpe se notaría el salto
    func duck(_ isDucked: Bool) {
        let target = isDucked ? Self.duckedLevel : 1
        guard target != duckTarget else { return }
        duckTarget = target
        log.info("\(isDucked ? "Más bajo" : "Vuelve a su volumen", privacy: .public)")
        duckFade?.cancel()
        let start = duckLevel
        duckFade = Task { [weak self] in
            let steps = 20
            for step in 1...steps {
                try? await Task.sleep(for: .milliseconds(15))
                guard !Task.isCancelled, let self else { return }
                duckLevel = start + (target - start) * Float(step) / Float(steps)
                applyVolume()
            }
        }
    }

    private func applyVolume() {
        engine.mainMixerNode.outputVolume = volume * duckLevel
    }

    init() {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)!
        self.format = format
        let customSounds = CustomSoundStore(folder: CustomSoundStore.appFolder, format: format)
        self.customSounds = customSounds
        sounds = CurrentSounds(
            format: format, load: { try PackLoader(format: format).load($0) }, loadCustom: customSounds.load
        )
        for _ in 0..<Self.playerCount {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        engine.prepare()

        // Al cambiar la salida de audio (cascos, AirPods…) macOS para el motor: se arranca otra vez
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.outputDidChange() }
        }
    }

    /// Al pararse el motor, los reproductores que ya habían sonado se quedan diciendo que suenan
    /// (`isPlaying`), así que `schedule` no les vuelve a dar `play()` y todo queda mudo hasta
    /// reiniciar la app. Se paran a mano para que el siguiente sonido los arranque
    private func outputDidChange() {
        let sampleRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        log.info("Cambió la salida de audio (\(sampleRate, privacy: .public) Hz); rearranco el motor")
        for player in players { player.stop() }
        // Con la salida soltada no se vuelve a abrir: ya lo hará el siguiente sonido
        if silenceWait != nil { startIfNeeded() }
    }

    //- Soltar la salida sin sonidos -

    /// Con el motor en marcha, macOS no deja que el Mac se duerma solo, aunque no suene nada. Tras
    /// este rato sin sonidos se para, y el siguiente lo arranca: ese suena entre 10 y 115 ms más
    /// tarde, según los altavoces, así que el rato es largo para que pase poco
    static let silenceDelay: Duration = .seconds(5 * 60)
    private var lastSound = ContinuousClock.now
    /// La espera en marcha, una para todos los sonidos. Sin ella, la salida está soltada
    private var silenceWait: Task<Void, Never>?

    private func soundDidStart() {
        lastSound = .now
        guard silenceWait == nil else { return }
        silenceWait = Task { [weak self] in
            // Si ha sonado algo mientras esperaba, espera lo que falte desde ese sonido
            while let deadline = self?.lastSound.advanced(by: Self.silenceDelay), ContinuousClock.now < deadline {
                try? await Task.sleep(until: deadline, tolerance: .seconds(5), clock: .continuous)
            }
            self?.releaseOutput()
        }
    }

    private func releaseOutput() {
        silenceWait = nil
        engine.stop()
        // Como al cambiar de salida: sin pararlos, se quedan diciendo que suenan y TICS vuelve muda
        for player in players { player.stop() }
        log.info("Sin sonidos un rato: suelto la salida de audio")
    }

    func load(_ soundPack: SoundPack) throws {
        let started = ContinuousClock.now
        try sounds.use(soundPack)
        log.info("Pack \(soundPack.name, privacy: .public) cargado en \(ContinuousClock.now - started, privacy: .public)")
    }

    func play(_ event: KeyEvent) {
        // Si la tecla tiene variantes, cada pulsación elige una al azar
        guard let sound = sounds.sound(for: event), let buffer = sound.variants.randomElement(),
              schedule(buffer, volume: sound.volume) else { return }
        if !event.isRepeat { logLatency(of: event) }
    }

    //- Ajustes del teclado -

    /// Los ajustes del teclado, con la lista de packs de la que salen sus sonidos. Solo se rehace lo
    /// que ha cambiado, y un pack de origen se lee del disco solo si hace falta algo que no estaba
    func useKeyboardSettings(_ settings: KeyboardSettings, packs: [SoundPack]) {
        sounds.use(settings, packs: packs)
    }

    //- Ratón -

    func playClick(_ button: MouseButton, isDown: Bool) {
        guard let buffer = sounds.clicks(button, isDown: isDown).randomElement() else { return }
        schedule(buffer)
    }

    func playDragTick(volume: Float) {
        guard let buffer = sounds.dragTicks.randomElement() else { return }
        schedule(buffer, volume: volume)
    }

    func playScrollTick(volume: Float) {
        guard let buffer = sounds.scrollTicks.randomElement() else { return }
        schedule(buffer, volume: volume)
    }

    /// Una muestra de un sonido del ratón, en los ajustes: un clic (pulsar y soltar), o unos
    /// cuantos del arrastre o de la rueda, que uno solo no se parece a cómo suenan
    func playSample(_ sound: MouseSound) {
        Task {
            switch sound.button {
            case let button?:
                playClick(button, isDown: true)
                try? await Task.sleep(for: .milliseconds(90))
                playClick(button, isDown: false)
            case nil:
                for _ in 0..<5 {
                    if sound == .drag { playDragTick(volume: 1) } else { playScrollTick(volume: 1) }
                    try? await Task.sleep(for: .milliseconds(sound == .drag ? 70 : 45))
                }
            }
        }
    }

    /// Le da el fragmento al siguiente reproductor del turno
    @discardableResult
    private func schedule(_ buffer: AVAudioPCMBuffer, volume: Float = 1) -> Bool {
        guard startIfNeeded() else { return false }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        // Cada reproductor guarda el último volumen: se fija siempre, no solo en las repeticiones
        player.volume = volume
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !player.isPlaying { player.play() }
        soundDidStart()
        return true
    }

    /// De la tecla al motor de audio, para medir la latencia de la app.
    /// Falta lo que tarda la salida de audio en sonar, que es del sistema
    private func logLatency(of event: KeyEvent) {
        guard event.timestamp > 0 else { return }
        let micros = (clock_gettime_nsec_np(CLOCK_UPTIME_RAW) &- event.timestamp) / 1000
        // En info: macOS no lo guarda en disco, solo lo ve quien escucha el log
        log.info("Latencia hasta el motor: \(micros, privacy: .public) µs")
    }

    /// Una tecla de muestra al elegir pack: la A, pulsada y soltada
    func playPreview() {
        playKeySample(KeyChord(KeyCodes.fallbackKey))
    }

    /// Una tecla o un atajo pulsado y soltado, con lo que suene ahora. No pasa por `play`: no es
    /// una tecla de verdad, y no debe tocar lo que recuerda de las que tienes pulsadas
    func playKeySample(_ chord: KeyChord) {
        func play(isDown: Bool) {
            if let buffer = sounds.keySounds(for: chord, isDown: isDown).randomElement() { schedule(buffer) }
        }
        play(isDown: true)
        Task {
            try? await Task.sleep(for: .milliseconds(90))
            play(isDown: false)
        }
    }

    @discardableResult
    private func startIfNeeded() -> Bool {
        if engine.isRunning { return true }
        do {
            try engine.start()
            return true
        } catch {
            log.error("El motor de audio no arranca: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
