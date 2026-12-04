//
//  LogrosView.swift
//  BikersRun
//

import SwiftUI

// el dato de la partida que revisa cada logro
enum Dato {
    case metros, monedas, rebases, claxones
}

// aqui se define cada logro: que dato revisa, cuanto pide y cuanto da
struct Logro: Identifiable {
    let id: String
    let nombre: String
    let texto: String
    let dato: Dato
    let meta: Int
    let premio: Int
}

// todos se tienen que cumplir en una sola partida
let logros = [
    Logro(id: "viajero", nombre: "Viajero", texto: "Recorre 3000 m",
          dato: .metros, meta: 3000, premio: 40),
    Logro(id: "carretera", nombre: "Dueño de la carretera", texto: "Recorre 10000 m",
          dato: .metros, meta: 10000, premio: 150),
    Logro(id: "leyenda", nombre: "Leyenda", texto: "Recorre 25000 m",
          dato: .metros, meta: 25000, premio: 500),
    Logro(id: "ahorrador", nombre: "Ahorrador", texto: "Junta 100 monedas",
          dato: .monedas, meta: 100, premio: 60),
    Logro(id: "millonario", nombre: "Millonario", texto: "Junta 300 monedas",
          dato: .monedas, meta: 300, premio: 250),
    Logro(id: "sinmiedo", nombre: "Sin miedo", texto: "Haz 25 rebases arriesgados",
          dato: .rebases, meta: 25, premio: 80),
    Logro(id: "allimite", nombre: "Al límite", texto: "Haz 80 rebases arriesgados",
          dato: .rebases, meta: 80, premio: 300),
    Logro(id: "escandaloso", nombre: "Escandaloso", texto: "Usa el claxon 4 veces",
          dato: .claxones, meta: 4, premio: 80),
    Logro(id: "ruidoso", nombre: "El terror del tráfico", texto: "Usa el claxon 8 veces",
          dato: .claxones, meta: 8, premio: 250)
]

// pantalla con los logros del corredor elegido
struct LogrosView: View {
    let corredor: Corredor

    private var ganados: Int {
        logros.filter { corredor.tiene($0) }.count
    }

    var body: some View {
        List {
            Section {
                ProgressView(value: Double(ganados), total: Double(logros.count)) {
                    Text("Ganados: \(ganados) de \(logros.count)")
                }
            }
            Section {
                ForEach(logros) { logro in
                    HStack {
                        Text(corredor.tiene(logro) ? "🏆" : "🔒").font(.title)
                        VStack(alignment: .leading) {
                            Text(logro.nombre).font(.headline)
                            Text(logro.texto).font(.caption)
                        }
                        Spacer()
                        Text(corredor.tiene(logro) ? "Ganado" : "+\(logro.premio) 🪙")
                    }
                }
            } footer: {
                Text("Cada logro se cumple en una sola partida y da su premio una vez.")
            }
        }
        .navigationTitle("Logros de \(corredor.nombre)")
        .navigationBarTitleDisplayMode(.inline)
    }
}
