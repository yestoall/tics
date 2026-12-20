//· MusicVolumeTests ·
// El volumen con música: cuál de los dos suena, y que los ajustes de antes se conservan

import Foundation
import Testing
@testable import Tics

@Test func conMusicaSuenaASuVolumenYSinEllaAlDeSiempre() {
    #expect(MusicVolume.sounding(volume: 0.25, music: 0.75, isLowered: false) == 0.75)
    #expect(MusicVolume.sounding(volume: 0.25, music: 0.125, isLowered: false) == 0.125)
    #expect(MusicVolume.sounding(volume: 0.25, music: nil, isLowered: false) == 0.25)
}

@Test(arguments: [nil, 0.05, 0.75])
func elBotonMasBajoNuncaSubeElVolumen(music: Double?) {
    let normal = MusicVolume.sounding(volume: 0.25, music: music, isLowered: false)
    let lowered = MusicVolume.sounding(volume: 0.25, music: music, isLowered: true)
    #expect(lowered == normal * MusicVolume.loweredLevel)
}

@Test func laPrimeraVezSaleAlDobleSinPasarDelCienPorCien() {
    #expect(MusicVolume.first(volume: 0.25) == 0.5)
    #expect(MusicVolume.first(volume: 0.75) == 1)
}

private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
    let name = "MusicVolumeTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    try body(defaults)
}

@Test func quienBajabaConOtroAudioSigueBajandoLoMismo() throws {
    try withDefaults { defaults in
        // El interruptor de antes salía encendido: sin tocarlo, no estaba guardado
        let saved = MusicVolume.saved(in: defaults, volume: 0.5, hasChosenApps: true)
        #expect(saved == MusicVolume(isOn: true, value: 0.2))
        defaults.set(false, forKey: MusicVolume.oldSwitchKey)
        #expect(!MusicVolume.saved(in: defaults, volume: 0.5, hasChosenApps: true).isOn)
    }
}

@Test func sinAppsMarcadasSaleApagado() throws {
    try withDefaults { defaults in
        #expect(MusicVolume.saved(in: defaults, volume: 0.5, hasChosenApps: false) == MusicVolume(isOn: false, value: nil))
    }
}

@Test func loGuardadoMandaSobreElInterruptorDeAntes() throws {
    try withDefaults { defaults in
        defaults.set(true, forKey: MusicVolume.oldSwitchKey)
        let chosen = MusicVolume(isOn: false, value: 0.75)
        chosen.save(in: defaults)
        #expect(MusicVolume.saved(in: defaults, volume: 0.5, hasChosenApps: true) == chosen)
    }
}
