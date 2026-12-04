//
//  AjustesView.swift
//  BikersRun
//

import SwiftUI
import CoreMotion

// pantalla de ajustes que se abre desde el menu
struct AjustesView: View {
    var body: some View {
        Form {
            OpcionesView()
        }
        .navigationTitle("Ajustes")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// las opciones se usan en la pantalla de ajustes y tambien en el menu de pausa.
// appstorage las guarda en el iphone, por eso se recuerdan al cerrar la app
struct OpcionesView: View {
    @AppStorage("control") private var control = Control.tactil
    @AppStorage("sensibilidad") private var sensibilidad = 1.5
    @AppStorage("modoNoche") private var modoNoche = true
    @AppStorage("sonido") private var sonido = true
    @AppStorage("vibracion") private var vibracion = true
    private static let hayGiroscopio = CMMotionManager().isDeviceMotionAvailable

    var body: some View {
        // el giroscopio solo sale si el iphone lo tiene
        Picker("Control", selection: $control) {
            ForEach(Control.allCases, id: \.self) { opcion in
                if opcion != .giroscopio || Self.hayGiroscopio {
                    Text(opcion.rawValue).tag(opcion)
                }
            }
        }
        .pickerStyle(.segmented)
        if control == .giroscopio {
            HStack {
                Text("Sensibilidad")
                Slider(value: $sensibilidad, in: 0.8...2.5)
            }
        }
        Toggle("Modo noche", isOn: $modoNoche)
        Toggle("Sonido", isOn: $sonido)
        Toggle("Vibración", isOn: $vibracion)
    }
}
