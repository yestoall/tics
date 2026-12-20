//· MusicVolume ·
// El volumen que tiene TICS mientras suena una de las apps marcadas, aparte del de siempre. Es fijo,
// no sigue lo que suena: seguir el nivel real de la música pediría el permiso de grabar el audio del
// sistema

import Foundation

struct MusicVolume: Equatable {
    var isOn: Bool
    /// nil hasta que se enciende por primera vez (`first`)
    var value: Double?

    /// La parte de lo que sonaría que queda con el botón «Más bajo»
    static let loweredLevel = 0.4

    /// Con el que sale al encenderlo por primera vez: el doble del de siempre, para que las teclas
    /// se oigan por encima de la música
    static func first(volume: Double) -> Double { min(volume * 2, 1) }

    /// Lo que suena de verdad. `music` es el volumen con música, o nil si ahora no toca. El botón
    /// «Más bajo» baja el que toque de los dos, así que nunca hace sonar más alto
    static func sounding(volume: Double, music: Double?, isLowered: Bool) -> Double {
        (music ?? volume) * (isLowered ? loweredLevel : 1)
    }

    //- Ajuste guardado -

    static let switchKey = "usesMusicVolume"
    static let valueKey = "musicVolume"
    /// El interruptor «Más bajo con otro audio» (hasta la 0.5.0), que salía encendido
    static let oldSwitchKey = "lowersWithOtherAudio"

    /// El guardado. Quien bajaba con otro audio al 40 % sigue igual: encendido y con ese volumen. Sin
    /// apps marcadas no bajaba nunca, así que sale apagado, como en una instalación nueva
    static func saved(in defaults: UserDefaults, volume: Double, hasChosenApps: Bool) -> Self {
        if let isOn = defaults.object(forKey: switchKey) as? Bool {
            return Self(isOn: isOn, value: defaults.object(forKey: valueKey) as? Double)
        }
        let wasLowering = hasChosenApps && (defaults.object(forKey: oldSwitchKey) as? Bool ?? true)
        return wasLowering ? Self(isOn: true, value: volume * 0.4) : Self(isOn: false, value: nil)
    }

    func save(in defaults: UserDefaults) {
        defaults.set(isOn, forKey: Self.switchKey)
        if let value { defaults.set(value, forKey: Self.valueKey) }
    }
}
