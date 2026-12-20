//· OtherAudioChoiceTests ·
// Con otro audio: TICS cambia de volumen solo por las apps marcadas, y el panel enseña cuáles marcar

import Testing
@testable import Tics

@Test func cuentanSoloLasAppsMarcadas() {
    #expect(OtherAudioChoice.marked(playing: ["Dia", "Música"], chosen: ["Música"]) == ["Música"])
    #expect(OtherAudioChoice.marked(playing: ["Dia", "FaceTime"], chosen: ["Música"]).isEmpty)
}

@Test func sinNingunaMarcadaNoCuentaNinguna() {
    #expect(OtherAudioChoice.marked(playing: ["Música"], chosen: []).isEmpty)
}

@Test func elPanelEnseñaLasMarcadasYLasQueSuenanSinMarcar() {
    let list = OtherAudioChoice.list(playing: ["Dia", "Música"], chosen: ["Spotify", "Música"])
    #expect(list == ["Música", "Spotify", "Dia"])
}

@Test func unaMarcadaQueNoSuenaSigueEnElPanel() {
    #expect(OtherAudioChoice.list(playing: [], chosen: ["Música"]) == ["Música"])
    #expect(OtherAudioChoice.list(playing: [], chosen: []).isEmpty)
}
