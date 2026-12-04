//
//  CorredoresView.swift
//  BikersRun
//

import SwiftUI
import SwiftData

// pantalla con la lista de corredores guardados
struct CorredoresView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Corredor.nombre) private var corredores: [Corredor]
    @AppStorage("corredorElegido") private var elegido = ""
    @State private var creando = false
    @State private var editando: Corredor?

    var body: some View {
        List {
            Section {
                if corredores.isEmpty {
                    Text("Aún no hay corredores. Toca + para crear uno.")
                }
                ForEach(corredores) { corredor in
                    HStack {
                        FotoCorredor(foto: corredor.foto, tamano: 50)
                        VStack(alignment: .leading) {
                            Text(corredor.nombre).font(.headline)
                            Text("Récord: \(corredor.record) m · Monedas: \(corredor.monedas)")
                                .font(.caption)
                        }
                        Spacer()
                        if corredor.codigo.uuidString == elegido {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                    .contentShape(Rectangle())
                    // aqui con un toque se elige el corredor que va a jugar
                    .onTapGesture { elegido = corredor.codigo.uuidString }
                    // aqui deslizando la fila se puede editar o eliminar
                    .swipeActions {
                        Button("Eliminar", role: .destructive) {
                            eliminar(corredor)
                        }
                        Button("Editar") { editando = corredor }
                            .tint(.blue)
                    }
                }
            } footer: {
                Text("Toca un corredor para elegirlo. Desliza a la izquierda para editar o eliminar.")
            }
        }
        .navigationTitle("Corredores")
        .toolbar {
            Button {
                creando = true
            } label: {
                Image(systemName: "plus")
            }
        }
        .sheet(isPresented: $creando) {
            CorredorFormView(corredor: nil)
        }
        .sheet(item: $editando) { corredor in
            CorredorFormView(corredor: corredor)
        }
    }

    private func eliminar(_ corredor: Corredor) {
        if corredor.codigo.uuidString == elegido { elegido = "" }
        context.delete(corredor)
        try? context.save()
    }
}

// vista pequeña para mostrar la foto del corredor en circulo
struct FotoCorredor: View {
    let foto: Data?
    let tamano: CGFloat

    var body: some View {
        if let foto, let imagen = UIImage(data: foto) {
            Image(uiImage: imagen)
                .resizable().scaledToFill()
                .frame(width: tamano, height: tamano)
                .clipShape(Circle())
        } else {
            Image(systemName: "person.circle.fill")
                .resizable()
                .frame(width: tamano, height: tamano)
                .foregroundStyle(.gray)
        }
    }
}
