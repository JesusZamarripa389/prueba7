//
//  GameModel.swift
//  BikersRun
//

import SwiftUI
import Combine
import CoreMotion
import AVFoundation

// aqui se guardan los datos de cada carro que va bajando
struct Carro: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    let imagen: String
    // velocidad hacia los lados (0 = baja derecho)
    var lado: CGFloat = 0
    // true si paso muy cerca de la moto, y true si ya quedo atras
    var cerca = false
    var rebasado = false
}

// las cosas que se pueden recoger, el texto es el nombre de su imagen
enum TipoObjeto: String {
    case moneda = "moneda"
    case iman = "iman"
    case escudo = "escudo"
    case rayo = "rayo"
}

struct Objeto: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    let tipo: TipoObjeto
}

// las tres formas de mover la moto
enum Control: String, CaseIterable {
    case tactil = "Táctil"
    case giroscopio = "Giroscopio"
    case slider = "Slider"
}

@MainActor
final class GameModel: ObservableObject {
    @Published var motoX: CGFloat = 0.5
    @Published var carros: [Carro] = []
    @Published var objetos: [Objeto] = []
    @Published var distancia: Double = 0
    // lo que se consigue en la partida
    @Published var monedas = 0
    @Published var rebases = 0
    @Published var claxones = 0
    // poderes: segundos de iman y si se tiene escudo
    @Published var iman: Double = 0
    @Published var escudo = false
    // mensaje corto que sale arriba de la carretera
    @Published var aviso = ""
    @Published var gameOver = false
    @Published var paused = false
    @Published var sensorAvailable = false
    @Published var inclinacion: Double = 0
    // segundos que quedan de invencibilidad y segundos para poder usar el claxon
    @Published var invencible: Double = 0
    @Published var recarga: Double = 20
    // cuenta regresiva antes de arrancar (3, 2, 1)
    @Published var cuenta: Double = 3
    // grados que se inclina el dibujo de la moto al moverse
    @Published var giro: Double = 0
    // -1 = izquierda, 0 = quieto, 1 = derecha (lo cambian los toques en los lados)
    var direccion: CGFloat = 0
    private let motion = CMMotionManager()
    // aqui van los reproductores de sonidoMoto.mp3, claxon.mp3 y moneda.mp3
    private var motor: AVAudioPlayer?
    private var claxon: AVAudioPlayer?
    private var sonidoMoneda: AVAudioPlayer?
    private var moto = "moto"
    private var active = false
    private var lastTime: Date?
    private var tiempoCarro: Double = 0
    private var tiempoObjeto: Double = 2
    private var tiempoAviso: Double = 0
    private let imagenes = ["carroAzul", "carroRojo", "carroVerde",
                            "carroTaxi", "carroCamioneta", "carroPatrulla"]
    private let tiempoInvencible: Double = 10
    // la moto morada recarga el claxon en la mitad del tiempo
    private var tiempoRecarga: Double { moto == "motoMorada" ? 10 : 20 }
    private let zonas = ["Ciudad", "Desierto", "Nieve", "Noche"]
    // la carretera y los objetos bajan mas rapido que los carros,
    // asi parece que los carros tambien van avanzando
    private let rapidezCarretera: CGFloat = 1.5

    // cada 1500 metros se cambia de zona
    var zona: Int { Int(distancia) / 1500 }
    var nombreZona: String { zonas[zona % zonas.count] }
    // cuanto ha bajado la imagen de la carretera (de 0 a 1 y vuelve a empezar)
    var avanceCarretera: CGFloat {
        (CGFloat(distancia) / 100 * rapidezCarretera).truncatingRemainder(dividingBy: 1)
    }
    // solo es para mostrar en pantalla
    var kmh: Int { Int(velocidad * 200) }

    // hasta donde puede llegar la moto y a que altura de la pantalla va
    let limites: ClosedRange<CGFloat> = 0.15...0.85
    let motoY: CGFloat = 0.8
    private var xAnterior: CGFloat = 0.5

    // aqui se leen los ajustes que se guardan en la pantalla de ajustes
    private let ajustes = UserDefaults.standard
    private var control: Control {
        Control(rawValue: ajustes.string(forKey: "control") ?? "") ?? .tactil
    }
    private var sonido: Bool { ajustes.object(forKey: "sonido") as? Bool ?? true }
    private var vibracion: Bool { ajustes.object(forKey: "vibracion") as? Bool ?? true }
    private var sensibilidad: Double { ajustes.object(forKey: "sensibilidad") as? Double ?? 1.5 }

    // la velocidad sube poco a poco con la distancia, con un limite
    var velocidad: CGFloat {
        min(0.9, 0.35 + CGFloat(distancia) / 3000)
    }

    func start() {
        active = true
        lastTime = nil
        // aqui se enciende el giroscopio (device motion) si el iphone lo tiene
        sensorAvailable = motion.isDeviceMotionAvailable
        if sensorAvailable && !motion.isDeviceMotionActive {
            motion.deviceMotionUpdateInterval = 1.0 / 60.0
            motion.startDeviceMotionUpdates()
        }
        if !sensorAvailable && control == .giroscopio {
            ajustes.set(Control.tactil.rawValue, forKey: "control")
        }
        // aqui se enciende el sensor de proximidad (el que esta junto a la bocina)
        UIDevice.current.isProximityMonitoringEnabled = true
        // con el giroscopio no se toca la pantalla, asi evitamos que se apague sola
        UIApplication.shared.isIdleTimerDisabled = true
        prepararSonido()
        sonarMotor()
    }
    func stop() {
        active = false
        lastTime = nil
        direccion = 0
        motion.stopDeviceMotionUpdates()
        UIDevice.current.isProximityMonitoringEnabled = false
        UIApplication.shared.isIdleTimerDisabled = false
        motor?.pause()
        claxon?.pause()
    }
    // aqui se cargan los sonidos, el de la moto se repite sin fin
    private func prepararSonido() {
        guard motor == nil else { return }
        // .playback hace que suene aunque el iphone este en modo silencio
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        motor = cargarSonido("sonidoMoto")
        motor?.numberOfLoops = -1
        motor?.volume = 0.5
        claxon = cargarSonido("claxon")
        sonidoMoneda = cargarSonido("moneda")
    }
    private func cargarSonido(_ nombre: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: nombre, withExtension: "mp3"),
              let sonido = try? AVAudioPlayer(contentsOf: url)
        else {
            print("no se pudo cargar \(nombre).mp3")
            return nil
        }
        sonido.prepareToPlay()
        return sonido
    }
    // aqui se decide si el motor debe sonar o estar callado
    private func sonarMotor() {
        if active && !paused && !gameOver && sonido { motor?.play() }
        else { motor?.pause() }
    }
    private func sonar(_ efecto: AVAudioPlayer?) {
        guard sonido else { return }
        efecto?.currentTime = 0
        efecto?.play()
    }
    private func vibrar(_ fuerza: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard vibracion else { return }
        UIImpactFeedbackGenerator(style: fuerza).impactOccurred()
    }
    func move(to x: CGFloat) {
        guard active, !paused, !gameOver else { return }
        motoX = min(limites.upperBound, max(limites.lowerBound, x))
    }
    func pausar() {
        guard !paused, !gameOver else { return }
        paused = true
        direccion = 0
        motor?.pause()
        claxon?.pause()
    }
    func continuar() {
        paused = false
        lastTime = nil
        // da tiempo de acomodarse antes de seguir
        cuenta = 3
        sonarMotor()
    }
    // aqui el doble tap toca el claxon y da 10 segundos de invencibilidad
    func tocarClaxon() {
        guard active, !paused, !gameOver, cuenta == 0,
              invencible == 0, recarga == 0 else { return }
        invencible = tiempoInvencible
        claxones += 1
        sonar(claxon)
        vibrar(.heavy)
    }
    // aqui se recibe la moto del corredor para aplicar su ventaja
    func elegirMoto(_ id: String) {
        moto = id
        reset()
    }
    func reset() {
        motoX = 0.5
        xAnterior = 0.5
        giro = 0
        cuenta = 3
        carros = []
        objetos = []
        monedas = 0
        rebases = 0
        claxones = 0
        iman = 0
        // la moto verde empieza con escudo
        escudo = moto == "motoVerde"
        aviso = ""
        tiempoObjeto = 2
        distancia = 0
        gameOver = false
        paused = false
        invencible = 0
        recarga = tiempoRecarga
        direccion = 0
        tiempoCarro = 0
        lastTime = nil
        // al reiniciar vuelve a sonar la moto
        sonarMotor()
    }
    func tick(_ now: Date) {
        guard active, !paused, !gameOver else {
            lastTime = nil
            return
        }
        // si se tapa el sensor de proximidad (ej. al guardar el iphone) se pausa solo
        if UIDevice.current.proximityState {
            pausar()
            return
        }
        let elapsed = now.timeIntervalSince(lastTime ?? now)
        let dt = CGFloat(min(0.05, max(0, elapsed)))
        lastTime = now

        // aqui el giroscopio y el acelerometro dicen hacia donde esta el piso (gravity)
        // y con eso se saca cuanto se inclina el iphone, acostado o parado
        if let data = motion.deviceMotion {
            let angulo = asin(min(1, max(-1, data.gravity.x)))
            inclinacion = angulo * 180 / .pi
            if control == .giroscopio {
                move(to: 0.5 + CGFloat(angulo * sensibilidad))
            }
        }
        // con el tactil se mueve segun el lado presionado (el slider cambia motoX directo)
        if control == .tactil {
            move(to: motoX + direccion * 0.9 * dt)
        }

        // la moto se ladea segun que tan rapido se mueve hacia un lado
        let ladeo = min(15, max(-15, Double((motoX - xAnterior) / max(dt, 0.001)) * 18))
        giro += (ladeo - giro) * min(1, 10 * Double(dt))
        xAnterior = motoX

        // durante la cuenta regresiva solo se puede mover la moto
        if cuenta > 0 {
            cuenta = max(0, cuenta - Double(dt))
            return
        }

        // aqui se suma la distancia recorrida en metros
        let zonaAnterior = zona
        distancia += Double(velocidad * dt) * 100
        if zona != zonaAnterior { avisar("Zona: \(nombreZona)") }

        // el aviso se borra solo despues de un momento
        tiempoAviso -= Double(dt)
        if tiempoAviso <= 0 { aviso = "" }

        // aqui se genera un carro nuevo en cualquier parte de la carretera.
        // 1 de cada 3 sale justo frente a la moto, asi no hay lugares seguros
        tiempoCarro -= Double(dt)
        if tiempoCarro <= 0 {
            let frenteALaMoto = Int.random(in: 1...3) == 1
            var carro = Carro(x: frenteALaMoto ? motoX : CGFloat.random(in: limites),
                              y: -0.1,
                              imagen: imagenes.randomElement() ?? "carroRojo")
            // desde la segunda zona, 1 de cada 3 carros se va moviendo de lado
            if zona > 0 && Int.random(in: 1...3) == 1 {
                carro.lado = Bool.random() ? 0.15 : -0.15
            }
            carros.append(carro)
            // en cada zona salen mas seguido, hasta la quinta
            let menos = 0.1 * Double(min(zona, 4))
            tiempoCarro = Double.random(in: (0.7 - menos)...(1.3 - menos))
        }

        // los carros bajan y se borran cuando salen de la pantalla
        for i in carros.indices {
            carros[i].y += velocidad * dt
            carros[i].x += carros[i].lado * dt
            // al llegar a la orilla se regresa
            if carros[i].x < limites.lowerBound { carros[i].lado = abs(carros[i].lado) }
            if carros[i].x > limites.upperBound { carros[i].lado = -abs(carros[i].lado) }
        }
        carros.removeAll { $0.y > 1.1 }

        moverObjetos(dt)

        // aqui se revisa si la moto choca con algun carro
        let choca = carros.contains { chocaCon($0) }

        if invencible > 0 {
            invencible = max(0, invencible - Double(dt))
            if invencible == 0 {
                // si se acaba encima de un carro, se espera a que termine de pasar
                if choca { invencible = 0.01 } else { recarga = tiempoRecarga }
            }
        } else {
            recarga = max(0, recarga - Double(dt))
            if choca && escudo {
                // el escudo aguanta un choque y quita el carro
                escudo = false
                carros.removeAll { chocaCon($0) }
                avisar("¡El escudo te salvó!")
                vibrar(.heavy)
            } else if choca {
                chocar()
                return
            }
            revisarRebases()
        }
    }
    // aqui se comparan las cajas invisibles de la moto y del carro
    private func chocaCon(_ carro: Carro) -> Bool {
        let cajaMoto = CGRect(x: motoX - 0.04, y: motoY - 0.04, width: 0.08, height: 0.08)
        let cajaCarro = CGRect(x: carro.x - 0.05, y: carro.y - 0.06,
                               width: 0.10, height: 0.12)
        return cajaMoto.intersects(cajaCarro)
    }
    // si un carro pasa casi rozando la moto se ganan monedas extra
    private func revisarRebases() {
        for i in carros.indices where !carros[i].rebasado {
            if abs(carros[i].y - motoY) < 0.1 && abs(carros[i].x - motoX) < 0.16 {
                carros[i].cerca = true
            }
            if carros[i].y > motoY + 0.1 {
                carros[i].rebasado = true
                if carros[i].cerca {
                    rebases += 1
                    // la moto dorada gana mas en cada rebase
                    let premio = moto == "motoDorada" ? 5 : 2
                    monedas += premio
                    avisar("¡Rebase arriesgado! +\(premio) 🪙")
                    vibrar(.light)
                }
            }
        }
    }
    // aqui salen, bajan y se recogen las monedas y los poderes
    private func moverObjetos(_ dt: CGFloat) {
        iman = max(0, iman - Double(dt))
        tiempoObjeto -= Double(dt)
        if tiempoObjeto <= 0 {
            let x = CGFloat.random(in: limites)
            if Int.random(in: 1...5) == 1 {
                // 1 de cada 5 veces sale un poder
                let poderes: [TipoObjeto] = [.iman, .escudo, .rayo]
                objetos.append(Objeto(x: x, y: -0.1, tipo: poderes.randomElement() ?? .iman))
            } else {
                // las demas veces sale una fila de 3 a 5 monedas
                for i in 0..<Int.random(in: 3...5) {
                    objetos.append(Objeto(x: x, y: -0.1 - CGFloat(i) * 0.08, tipo: .moneda))
                }
            }
            tiempoObjeto = Double.random(in: 2...3)
        }
        for i in objetos.indices {
            objetos[i].y += velocidad * rapidezCarretera * dt
            // con el iman las monedas cercanas se van hacia la moto
            if iman > 0 && objetos[i].tipo == .moneda && objetos[i].y > 0.4 {
                objetos[i].x += (motoX - objetos[i].x) * min(1, 12 * dt)
            }
        }
        for objeto in objetos where toca(objeto) { recoger(objeto.tipo) }
        objetos.removeAll { toca($0) || $0.y > 1.1 }
    }
    private func toca(_ objeto: Objeto) -> Bool {
        abs(objeto.x - motoX) < 0.08 && abs(objeto.y - motoY) < 0.08
    }
    // aqui se decide que da cada objeto
    private func recoger(_ tipo: TipoObjeto) {
        switch tipo {
        case .moneda:
            monedas += 1
        case .iman:
            // con la moto azul el iman dura el doble
            iman = moto == "motoAzul" ? 16 : 8
            avisar("¡Imán de monedas!")
        case .escudo:
            escudo = true
            avisar("¡Escudo! Aguantas un choque")
        case .rayo:
            // si el claxon no se estaba recargando, da monedas
            if recarga > 0 {
                recarga = 0
                avisar("¡Claxon listo!")
            } else {
                monedas += 5
                avisar("+5 🪙")
            }
        }
        sonar(sonidoMoneda)
    }
    private func avisar(_ texto: String) {
        aviso = texto
        tiempoAviso = 1.5
    }
    // al chocar se apaga la moto y el iphone vibra
    private func chocar() {
        gameOver = true
        direccion = 0
        motor?.stop()
        motor?.currentTime = 0
        if vibracion {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}
