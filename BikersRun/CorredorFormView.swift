//
//  CorredorFormView.swift
//  BikersRun
//

import SwiftUI
import SwiftData
import PhotosUI

// formulario para crear un corredor nuevo o editar uno que ya existe
struct CorredorFormView: View {
    let corredor: Corredor?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var corredores: [Corredor]
    @AppStorage("corredorElegido") private var elegido = ""
    @State private var nombre = ""
    @State private var foto: Data?
    @State private var item: PhotosPickerItem?

    private var nombreLimpio: String {
        nombre.trimmingCharacters(in: .whitespaces)
    }

    // aqui se valida el nombre: no vacio, no muy largo y que no se repita
    private var error: String? {
        if nombreLimpio.isEmpty { return "Escribe un nombre." }
        if nombreLimpio.count > 15 { return "Máximo 15 letras." }
        let repetido = corredores.contains {
            $0.nombre.lowercased() == nombreLimpio.lowercased()
                && $0.codigo != corredor?.codigo
        }
        if repetido { return "Ya existe un corredor con ese nombre." }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Foto") {
                    HStack {
                        Spacer()
                        FotoCorredor(foto: foto, tamano: 110)
                        Spacer()
                    }
                    // aqui se abre la galeria para elegir una foto
                    PhotosPicker("Elegir foto de la galería",
                                 selection: $item, matching: .images)
                }
                Section("Nombre") {
                    TextField("ej. Mario, Jesús, Lina...", text: $nombre)
                    if let error {
                        Text(error).font(.caption).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(corredor == nil ? "Nuevo corredor" : "Editar corredor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }
                        .disabled(error != nil)
                }
            }
            .onAppear {
                nombre = corredor?.nombre ?? ""
                foto = corredor?.foto
            }
            // aqui se carga la foto elegida y se comprime para que pese menos
            .onChange(of: item) { _, nuevo in
                Task {
                    if let datos = try? await nuevo?.loadTransferable(type: Data.self),
                       let imagen = UIImage(data: datos) {
                        foto = imagen.jpegData(compressionQuality: 0.5)
                    }
                }
            }
        }
    }

    private func guardar() {
        guard error == nil else { return }
        if let corredor {
            corredor.nombre = nombreLimpio
            corredor.foto = foto
        } else {
            let nuevo = Corredor(nombre: nombreLimpio, foto: foto)
            context.insert(nuevo)
            // si no habia corredor elegido, se elige el nuevo
            if elegido.isEmpty { elegido = nuevo.codigo.uuidString }
        }
        try? context.save()
        dismiss()
    }
}
