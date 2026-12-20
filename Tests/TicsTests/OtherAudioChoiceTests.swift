//· OtherAudioChoiceTests ·
// Más bajo con otro audio: TICS baja solo por las apps marcadas, y el panel enseña cuáles marcar

import Testing
@testable import Tics

@Test func bajaSoloPorLasAppsMarcadas() {
    #expect(OtherAudioChoice.lowering(playing: ["Dia", "Música"], chosen: ["Música"]) == ["Música"])
    #expect(OtherAudioChoice.lowering(playing: ["Dia", "FaceTime"], chosen: ["Música"]).isEmpty)
}

@Test func sinNingunaMarcadaNoBaja() {
    #expect(OtherAudioChoice.lowering(playing: ["Música"], chosen: []).isEmpty)
}

@Test func elPanelEnseñaLasMarcadasYLasQueSuenanSinMarcar() {
    let list = OtherAudioChoice.list(playing: ["Dia", "Música"], chosen: ["Spotify", "Música"])
    #expect(list == ["Música", "Spotify", "Dia"])
}

@Test func unaMarcadaQueNoSuenaSigueEnElPanel() {
    #expect(OtherAudioChoice.list(playing: [], chosen: ["Música"]) == ["Música"])
    #expect(OtherAudioChoice.list(playing: [], chosen: []).isEmpty)
}
