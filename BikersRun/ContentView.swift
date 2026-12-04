//
//  ContentView.swift
//  BikersRun
//

import SwiftUI
import SwiftData
import Combine
import CoreMotion

// pantalla principal: muestra el corredor elegido, sus motos y los botones del menu
@MainActor
struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Corredor.nombre) private var corredores: [Corredor]
    // aqui se recuerda que corredor esta elegido aunque se cierre la app
    @AppStorage("corredorElegido") private var elegido = ""
    // numero de la moto que se esta viendo en el menu
    @State private var motoVista = 0
    @State private var jugando = false
    @State private var motion = CMMotionManager()
    @State private var ultimoAgitado = Date.distantPast
    private let clock = Timer.publish(every: 1.0 / 60.0,
        on: .main, in: .common).autoconnect()

    private var corredor: Corredor? {
        corredores.first { $0.codigo.uuidString == elegido }
    }
    private var moto: Moto { motos[motoVista] }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("BIKERS RUN")
                    .font(.system(size: 38, weight: .black).italic())
                    .foregroundStyle(.orange)
                datosCorredor
                garage
                Text(moto.nombre).font(.title2.bold())
                Text(moto.ventaja).font(.subheadline).foregroundStyle(.secondary)
                botonJugar
                HStack(spacing: 10) {
                    NavigationLink { CorredoresView() } label: {
                        etiquetaMenu("Corredores", "person.2.fill")
                    }
                    if let corredor {
                        NavigationLink { LogrosView(corredor: corredor) } label: {
                            etiquetaMenu("Logros", "trophy.fill")
                        }
                    }
                    NavigationLink { AjustesView() } label: {
                        etiquetaMenu("Ajustes", "gearshape.fill")
                    }
                }
                .buttonStyle(.bordered)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemGroupedBackground))
            .contentShape(Rectangle())
            // aqui se detecta si se desliza la pantalla hacia un lado
            .gesture(DragGesture(minimumDistance: 30)
                .onEnded { value in
                    let lado = value.translation.width
                    guard abs(lado) > abs(value.translation.height) else { return }
                    cambiarMoto(lado < 0 ? 1 : -1)
                })
            .onAppear {
                mostrarMotoElegida()
                encenderSensor()
            }
            .onDisappear { motion.stopDeviceMotionUpdates() }
            .onReceive(clock) { revisarAgitado($0) }
        }
        // aqui va el pie de pantalla, se ve en todas las pantallas del menu
        .safeAreaInset(edge: .bottom) {
            Text("Jesús Zamarripa, Mario Moreno")
                .font(.caption2)
                .opacity(0.6)
        }
        // el juego se abre encima de todo, en pantalla completa
        .fullScreenCover(isPresented: $jugando) {
            if let corredor { GameView(corredor: corredor) }
        }
        // mientras se juega se apaga el sensor del menu
        .onChange(of: jugando) { _, enJuego in
            if enJuego { motion.stopDeviceMotionUpdates() } else { encenderSensor() }
        }
    }

    @ViewBuilder
    private var datosCorredor: some View {
        if let corredor {
            HStack(spacing: 12) {
                FotoCorredor(foto: corredor.foto, tamano: 48)
                VStack(alignment: .leading) {
                    Text(corredor.nombre).font(.headline)
                    Text("Récord: \(corredor.record) m")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image("moneda").resizable().frame(width: 26, height: 26)
                Text("\(corredor.monedas)").font(.title3.bold())
            }
            .padding(12)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        } else {
            Text("Elige o crea un corredor para poder jugar.")
                .multilineTextAlignment(.center)
        }
    }

    // aqui se ve la moto sobre la carretera, con flechas y puntos
    private var garage: some View {
        VStack {
            HStack {
                flecha("chevron.left", "Moto anterior", -1)
                Spacer()
                Image(moto.id)
                    .resizable().scaledToFit()
                    .shadow(color: .black.opacity(0.6), radius: 8, x: 4, y: 6)
                    .id(moto.id)
                    .transition(.scale.combined(with: .opacity))
                Spacer()
                flecha("chevron.right", "Moto siguiente", 1)
            }
            .frame(maxHeight: .infinity)
            HStack {
                ForEach(motos.indices, id: \.self) { i in
                    Circle()
                        .fill(i == motoVista ? Color.orange : Color.white.opacity(0.5))
                        .frame(width: 8, height: 8)
                }
            }
            Text("Desliza o agita el iPhone a un lado")
                .font(.caption)
                .foregroundStyle(.white)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Image("carreteraCiudad")
                .resizable().scaledToFill()
                .overlay(Color.black.opacity(0.25))
                .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func flecha(_ icono: String, _ texto: String, _ paso: Int) -> some View {
        Button { cambiarMoto(paso) } label: {
            Image(systemName: icono)
                .font(.title2.bold())
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.black.opacity(0.5))
                .clipShape(Circle())
        }
        .accessibilityLabel(texto)
    }

    private func etiquetaMenu(_ texto: String, _ icono: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icono).font(.title3)
            Text(texto).font(.caption)
        }
        .frame(maxWidth: .infinity)
    }

    // si ya tiene la moto puede jugar, si no, el boton sirve para comprarla
    @ViewBuilder
    private var botonJugar: some View {
        if let corredor {
            Button {
                if corredor.tiene(moto) {
                    jugando = true
                } else {
                    corredor.comprar(moto)
                    try? context.save()
                }
            } label: {
                Text(textoJugar(corredor))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.orange)
            .disabled(!corredor.tiene(moto) && corredor.monedas < moto.precio)
        }
    }

    private func textoJugar(_ corredor: Corredor) -> String {
        if corredor.tiene(moto) { return "JUGAR" }
        let falta = moto.precio - corredor.monedas
        if falta > 0 { return "Cuesta \(moto.precio), te faltan \(falta) monedas" }
        return "Comprar por \(moto.precio) monedas"
    }

    // al volver al menu se muestra la moto que usa el corredor elegido
    private func mostrarMotoElegida() {
        motoVista = motos.firstIndex { $0.id == corredor?.motoElegida } ?? 0
    }

    // aqui se pasa a la siguiente (1) o a la anterior (-1), y al final da la vuelta
    private func cambiarMoto(_ paso: Int) {
        withAnimation(.easeOut(duration: 0.2)) {
            motoVista = (motoVista + paso + motos.count) % motos.count
        }
        // si el corredor ya la compro, queda elegida para jugar
        if let corredor, corredor.tiene(moto) {
            corredor.motoElegida = moto.id
            try? context.save()
        }
    }

    private func encenderSensor() {
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 60.0
        motion.startDeviceMotionUpdates()
    }

    // aqui el acelerometro detecta si se agito el iphone hacia un lado.
    // se espera 1 segundo entre cada agitada para no saltarse varias motos
    private func revisarAgitado(_ ahora: Date) {
        guard motion.isDeviceMotionActive, let data = motion.deviceMotion,
              ahora.timeIntervalSince(ultimoAgitado) > 1 else { return }
        let fuerza = data.userAcceleration.x
        if abs(fuerza) > 1.2 {
            ultimoAgitado = ahora
            // el iphone da un valor negativo cuando se mueve a la derecha
            cambiarMoto(fuerza < 0 ? 1 : -1)
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Corredor.self, inMemory: true)
}
