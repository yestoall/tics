//· OtherAudioChoice ·
// Por qué apps cambia TICS de volumen: solo por las que marques. Tener la salida abierta no es sonar (una
// app de llamadas puede dejarla abierta en silencio), y cambiar por cualquiera daba falsas alarmas.
// Las apps se reconocen por su nombre, el mismo que enseña el panel

import Foundation

enum OtherAudioChoice {
    /// De las apps con la salida abierta, las marcadas: por ellas cambia TICS de volumen
    static func marked(playing: [String], chosen: Set<String>) -> [String] {
        playing.filter(chosen.contains)
    }

    /// Las apps que salen en el panel para marcar: las marcadas, por orden alfabético, y detrás las
    /// que suenan ahora sin marcar. Así la lista no se llena de procesos que pasaron una vez por el
    /// audio, y una app se marca mientras suena
    static func list(playing: [String], chosen: Set<String>) -> [String] {
        chosen.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            + playing.filter { !chosen.contains($0) }
    }
}
