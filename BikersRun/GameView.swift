//
//  GameView.swift
//  BikersRun
//

import SwiftUI
import SwiftData
import Combine

// pantalla del juego, ocupa todo el iphone
struct GameView: View {
    let corredor: Corredor
    @StateObject private var game = GameModel()
    @Environment(\.scenePhase) private var phase
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("control") private var control = Control.tactil
    @AppStorage("modoNoche") private var modoNoche = true
    @State private var nuevoRecord = false
    @State private var logrosNuevos: [Logro] = []
    private let clock = Timer.publish(every: 1.0 / 60.0,
        on: .main, in: .common).autoconnect()

    var body: some View {
        // las capas van una encima de otra: carretera, marcador y menus
        ZStack {
            carretera.ignoresSafeArea()
            marcador
            if game.paused { menuPausa }
            if game.gameOver { finPartida }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        // evita que se abra el centro de control por accidente al jugar
        .defersSystemGestures(on: .all)
        .preferredColorScheme(modoNoche ? .dark : .light)
        .onAppear {
            game.elegirMoto(corredor.motoElegida)
            if phase == .active { game.start() }
        }
        .onDisappear {
            game.stop()
            // si se sale sin chocar tambien se guarda lo que gano
            if !game.gameOver { guardarPartida() }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .active { game.start() }
            else {
                // al salir de la app se queda en pausa para no chocar al volver
                game.pausar()
                game.stop()
            }
        }
        .onReceive(clock) { game.tick($0) }
        .onChange(of: game.gameOver) { _, terminado in
            if terminado { guardarPartida() }
        }
    }

    // aqui se dibuja la carretera con todo lo que se mueve
    private var carretera: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                // dos imagenes iguales, una arriba de otra, bajan sin que se note el corte
                ForEach([CGFloat(-0.5), 0.5], id: \.self) { lugar in
                    Image("carretera" + game.nombreZona)
                        .resizable()
                        .frame(width: w, height: h + 1)
                        .position(x: w / 2, y: (lugar + game.avanceCarretera) * h)
                }
                // monedas y poderes
                ForEach(game.objetos) { objeto in
                    Image(objeto.tipo.rawValue)
                        .resizable().scaledToFit()
                        .frame(width: w * 0.1)
                        .position(x: objeto.x * w, y: objeto.y * h)
                }
                ForEach(game.carros) { carro in
                    Image(carro.imagen)
                        .resizable().scaledToFit()
                        .frame(width: w * 0.16, height: h * 0.14)
                        .shadow(color: .black.opacity(0.5), radius: 4, x: 3, y: 4)
                        .position(x: carro.x * w, y: carro.y * h)
                }
                // la moto se ladea al moverse y parpadea mientras es invencible
                Image(corredor.motoElegida)
                    .resizable().scaledToFit()
                    .frame(width: w * 0.15, height: h * 0.14)
                    .rotationEffect(.degrees(game.giro))
                    .opacity(Int(game.invencible * 6) % 2 == 1 ? 0.4 : 1)
                    .shadow(color: game.invencible > 0 ? Color.yellow : Color.black.opacity(0.5),
                            radius: game.invencible > 0 ? 12 : 4)
                    .position(x: game.motoX * w, y: game.motoY * h)
                // el circulo indica que se tiene escudo
                if game.escudo {
                    Circle()
                        .stroke(Color.cyan, lineWidth: 3)
                        .background(Circle().fill(Color.cyan.opacity(0.15)))
                        .frame(width: h * 0.15, height: h * 0.15)
                        .position(x: game.motoX * w, y: game.motoY * h)
                }
                if game.gameOver {
                    Text("💥")
                        .font(.system(size: w * 0.25))
                        .position(x: game.motoX * w, y: (game.motoY - 0.04) * h)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            // aqui se detecta si se presiona el lado izquierdo o derecho de la pantalla
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    game.direccion = value.location.x < w / 2 ? -1 : 1
                }
                .onEnded { _ in
                    game.direccion = 0
                })
            // aqui el doble tap toca el claxon, funciona junto con el gesto de arriba
            .simultaneousGesture(TapGesture(count: 2)
                .onEnded { game.tocarClaxon() })
        }
    }

    // aqui van la pausa, la distancia, las monedas y los poderes
    private var marcador: some View {
        VStack(spacing: 10) {
            HStack {
                Button { game.pausar() } label: {
                    Image(systemName: "pause.fill")
                        .font(.title2)
                        .frame(width: 48, height: 48)
                        .background(Color.black.opacity(0.6))
                        .clipShape(Circle())
                }
                .accessibilityLabel("Pausa")
                Spacer()
                VStack(spacing: 0) {
                    Text("\(Int(game.distancia)) m")
                        .font(.title.bold().monospacedDigit())
                    Text("\(game.kmh) km/h").font(.caption.monospacedDigit())
                }
                .etiqueta()
                Spacer()
                HStack(spacing: 4) {
                    Image("moneda").resizable().frame(width: 22, height: 22)
                    Text("\(game.monedas)").font(.headline.monospacedDigit())
                }
                .etiqueta()
            }
            Text(textoPoderes)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(game.invencible > 0 ? Color.yellow : Color.white)
                .etiqueta()
            if !game.aviso.isEmpty {
                Text(game.aviso).font(.headline).etiqueta()
            }
            Spacer()
            if game.cuenta > 0 && !game.paused {
                Text("\(Int(game.cuenta.rounded(.up)))")
                    .font(.system(size: 110, weight: .heavy))
                    .shadow(color: .black, radius: 8)
                    .allowsHitTesting(false)
                Text(textoControl).font(.headline).etiqueta()
                Spacer()
            }
            // abajo va el slider o la inclinacion, segun el control elegido
            if control == .slider {
                Slider(value: $game.motoX, in: game.limites)
                    .disabled(game.paused || game.gameOver)
                    .padding(.horizontal, 8)
                    .background(Color.black.opacity(0.4))
                    .clipShape(Capsule())
            }
            if control == .giroscopio {
                Text("Inclinación: \(Int(game.inclinacion))°")
                    .font(.caption.monospacedDigit()).etiqueta()
            }
        }
        .foregroundStyle(.white)
        .padding()
    }

    // aqui se arma la linea con el claxon y los poderes activos
    private var textoPoderes: String {
        var texto = textoClaxon
        if game.escudo { texto += "  🛡️" }
        if game.iman > 0 { texto += "  🧲 \(Int(game.iman.rounded(.up))) s" }
        return texto
    }
    private var textoClaxon: String {
        if game.invencible > 0 {
            return "¡Invencible! \(Int(game.invencible.rounded(.up))) s"
        }
        if game.recarga > 0 {
            return "Claxon en \(Int(game.recarga.rounded(.up))) s"
        }
        return "Claxon listo: doble tap"
    }
    private var textoControl: String {
        switch control {
        case .tactil: return "Mantén presionado un lado"
        case .giroscopio: return "Inclina el iPhone"
        case .slider: return "Mueve el slider de abajo"
        }
    }

    private var menuPausa: some View {
        tarjeta {
            Text("En pausa").font(.largeTitle.bold())
            // aqui se elige el control y los demas ajustes
            OpcionesView()
            Button { game.continuar() } label: {
                Text("Continuar").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            HStack {
                Button {
                    guardarPartida()
                    reiniciar()
                } label: {
                    Text("Reiniciar").frame(maxWidth: .infinity)
                }
                Button { dismiss() } label: {
                    Text("Salir").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)
        }
    }

    private var finPartida: some View {
        tarjeta {
            Text("GAME OVER").font(.largeTitle.bold())
            if nuevoRecord {
                Text("¡Nuevo récord!").font(.headline).foregroundStyle(.orange)
            }
            Text("Distancia conducida: \(Int(game.distancia)) m").font(.headline)
            Text("Récord: \(corredor.record) m")
            Text("🪙 \(game.monedas) · Rebases arriesgados: \(game.rebases)")
            ForEach(logrosNuevos) { logro in
                Text("🏆 \(logro.nombre) +\(logro.premio) 🪙")
                    .foregroundStyle(.orange)
            }
            Button { reiniciar() } label: {
                Text("Reiniciar").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            Button { dismiss() } label: {
                Text("Salir al menú").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    // el recuadro que usan los dos menus, tambien oscurece el fondo
    private func tarjeta<Contenido: View>(
        @ViewBuilder _ contenido: () -> Contenido) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 14) {
                contenido()
                Text("Jesús Zamarripa, Mario Moreno")
                    .font(.caption2)
                    .opacity(0.6)
            }
            .controlSize(.large)
            .padding(24)
            .frame(maxWidth: 340)
            .background(Color(uiColor: .systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .padding()
        }
    }

    private func reiniciar() {
        nuevoRecord = false
        logrosNuevos = []
        game.reset()
    }

    // aqui se guardan las monedas, los logros y el record si lo supero
    private func guardarPartida() {
        let metros = Int(game.distancia)
        corredor.monedas += game.monedas
        logrosNuevos = logros.filter { logro in
            !corredor.tiene(logro) && valor(logro.dato) >= logro.meta
        }
        for logro in logrosNuevos { corredor.ganar(logro) }
        if metros > corredor.record {
            corredor.record = metros
            nuevoRecord = true
        }
        try? context.save()
    }

    // aqui se saca el dato de la partida que pide cada logro
    private func valor(_ dato: Dato) -> Int {
        switch dato {
        case .metros: return Int(game.distancia)
        case .monedas: return game.monedas
        case .rebases: return game.rebases
        case .claxones: return game.claxones
        }
    }
}

// fondo oscuro para que los textos se lean sobre cualquier carretera
extension View {
    func etiqueta() -> some View {
        self.padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .allowsHitTesting(false)
    }
}
