//
//  Corredor.swift
//  BikersRun
//

import Foundation
import SwiftData

// aqui se define cada moto de la tienda (id es el nombre de su imagen)
struct Moto: Identifiable {
    let id: String
    let nombre: String
    let precio: Int
    let ventaja: String
}

// para agregar otra moto solo se pone su imagen en assets y una linea aqui.
// la ventaja se programa en gamemodel
let motos = [
    Moto(id: "moto", nombre: "Roja", precio: 0, ventaja: "Sin ventaja"),
    Moto(id: "motoAzul", nombre: "Azul", precio: 100, ventaja: "El imán dura el doble"),
    Moto(id: "motoVerde", nombre: "Verde", precio: 250, ventaja: "Empieza con una vida extra"),
    Moto(id: "motoMorada", nombre: "Morada", precio: 500,
         ventaja: "El claxon se recarga en la mitad de tiempo"),
    Moto(id: "motoDorada", nombre: "Dorada", precio: 1200,
         ventaja: "Los rebases arriesgados dan 5 monedas")
]

// aqui se define el corredor que se guarda en el telefono con swiftdata
@Model
final class Corredor {
    var codigo: UUID
    var nombre: String
    var record: Int
    // la foto se guarda como datos, fuera de la tabla para no hacerla pesada
    @Attribute(.externalStorage) var foto: Data?
    // cada corredor tiene sus propias monedas y motos.
    // llevan valor inicial para que los corredores ya guardados no se pierdan
    var monedas: Int = 0
    var motoElegida: String = "moto"
    // las motos compradas se guardan en un texto separado por comas
    var motosCompradas: String = "moto"
    // los logros ganados se guardan igual que las motos
    var logrosGanados: String = ""

    init(nombre: String, foto: Data?) {
        self.codigo = UUID()
        self.nombre = nombre
        self.record = 0
        self.foto = foto
    }

    func tiene(_ moto: Moto) -> Bool {
        motosCompradas.components(separatedBy: ",").contains(moto.id)
    }
    // aqui se compra la moto solo si alcanza y no la tiene
    func comprar(_ moto: Moto) {
        guard !tiene(moto), monedas >= moto.precio else { return }
        monedas -= moto.precio
        motosCompradas += "," + moto.id
        motoElegida = moto.id
    }
    func tiene(_ logro: Logro) -> Bool {
        logrosGanados.components(separatedBy: ",").contains(logro.id)
    }
    // aqui se gana el logro una sola vez y se da su premio
    func ganar(_ logro: Logro) {
        guard !tiene(logro) else { return }
        logrosGanados += "," + logro.id
        monedas += logro.premio
    }
}
