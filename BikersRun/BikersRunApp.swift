//
//  BikersRunApp.swift
//  BikersRun
//

import SwiftUI
import SwiftData

@main
struct BikersRunApp: App {
    @AppStorage("modoNoche") private var modoNoche = true

    var body: some Scene {
        WindowGroup {
            ContentView()
                // aqui se cambia entre modo claro y modo noche
                .preferredColorScheme(modoNoche ? .dark : .light)
        }
        // aqui se crea la base de datos local (swiftdata) para guardar los corredores
        .modelContainer(for: Corredor.self)
    }
}
