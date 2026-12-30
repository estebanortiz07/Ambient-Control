import SwiftUI

/// La cuadrícula de piezas. Horizontal: 4×3. Vertical: 2×5.
struct Inicio: View {
    private let e: CGFloat = 16
    var body: some View {
        GeometryReader { g in
            GlassEffectContainer(spacing: 6) {
                if g.size.width > g.size.height {
                    let a = (g.size.width - e * 3) / 4, h = (g.size.height - e * 2) / 3
                    HStack(spacing: e) {
                        VStack(spacing: e) {
                            PiezaMusica().frame(height: h * 2 + e)
                            PiezaEscenas().frame(height: h)
                        }.frame(width: a * 2 + e)
                        VStack(spacing: e) {
                            HStack(spacing: e) { PiezaReloj(); PiezaClima() }.frame(height: h)
                            PiezaLuces().frame(height: h)
                            PiezaTareas().frame(height: h)
                        }
                    }
                } else {
                    let h = g.size.height - e * 4
                    VStack(spacing: e) {
                        HStack(spacing: e) { PiezaReloj(); PiezaClima() }.frame(height: h * 0.192)
                        PiezaMusica(portada: 104).frame(height: h * 0.342)
                        PiezaLuces().frame(height: h * 0.186)
                        PiezaEscenas().frame(height: h * 0.12)
                        PiezaTareas(filas: 2).frame(height: h * 0.16)
                    }
                }
            }
        }
    }
}

@MainActor private func ir(_ p: Pagina) { withAnimation(.snappy(duration: 0.35)) { Navegacion.compartida.pagina = p } }

struct PiezaReloj: View {
    var body: some View {
        Button { Navegacion.compartida.descansar() } label: {
            TimelineView(.everyMinute) { t in
                VStack(spacing: 0) {
                    Text(t.date, format: .dateTime.weekday(.wide)).font(.headline)
                    Text(t.date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()))
                        .font(.system(size: 88, weight: .semibold, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText())
                    Text(t.date, format: .dateTime.day().month(.wide)).font(.subheadline.weight(.semibold)).opacity(0.8)
                }
                .lineLimit(1).minimumScaleFactor(0.5)
            }
            .padding(18).llenar().contentShape(.rect)
        }
        .buttonStyle(.plain).cristal()
        .accessibilityLabel(Text(Date.now, style: .time))
    }
}

struct PiezaClima: View {
    private let c = Clima.compartido
    var body: some View {
        Button { Navegacion.compartida.elegirCiudad() } label: {
            VStack(alignment: .leading, spacing: 2) {
                if let g = c.grados, let l = c.lugar {
                    Text(l.nombre).font(.headline)
                    Text("\(g)°").font(.system(size: 62, weight: .medium, design: .rounded))
                    Spacer(minLength: 0)
                    Image(systemName: c.icono).symbolRenderingMode(.multicolor).font(.title3)
                    Text(c.texto).font(.subheadline.weight(.semibold))
                    Text("\(c.minima)° a \(c.maxima)°" + (c.lluvia.map { "  Lluvia \($0) %" } ?? "")).font(.footnote).opacity(0.8)
                } else {
                    Image(systemName: "cloud.sun.fill").symbolRenderingMode(.multicolor).font(.largeTitle)
                    Spacer(minLength: 0)
                    Text(c.lugar == nil ? "Elige tu ciudad" : c.fallo ? "Sin conexión al clima" : "Buscando el clima").font(.headline)
                }
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .padding(18).llenar(.topLeading).contentShape(.rect)
        }
        .buttonStyle(.plain).cristal()
    }
}

struct PiezaMusica: View {
    var portada: CGFloat = 184
    private let mac = Mac.compartido
    var body: some View {
        Group {
            if mac.hayCancion {
                VStack(spacing: 14) {
                    Button { ir(.musica) } label: {
                        HStack(spacing: 18) {
                            Portada(radio: 20).frame(width: portada, height: portada)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(mac.estado.titulo).font(.title2.weight(.bold)).lineLimit(3)
                                Text(mac.estado.artista).font(.title3).opacity(0.8).lineLimit(1)
                                Text("En \(mac.nombre)").font(.footnote).opacity(0.65).lineLimit(1).padding(.top, 4)
                            }
                            Spacer(minLength: 0)
                        }.contentShape(.rect)
                    }.buttonStyle(.plain)
                    Spacer(minLength: 0)
                    Progreso()
                    ControlesMusica(tam: 64)
                }
                .padding(22)
            } else { SinMusica().padding(22) }
        }
        .llenar()
        .background { if mac.hayCancion { FondoPortada().clipShape(.rect(cornerRadius: 36, style: .continuous)) } }
        .cristal(tinte: .black.opacity(0.1))
    }
}

struct PiezaEscenas: View {
    private let luces = Luces.compartida
    var body: some View {
        HStack(spacing: 14) {
            ForEach(Escena.todas) { e in
                let activa = luces.encendidas && luces.escena == e.id
                Button {
                    luces.aplicar(e)
                    if e.id == "Dormir" { Navegacion.compartida.descansar(noche: true) }
                } label: {
                    VStack(alignment: .leading) {
                        Image(systemName: e.icono).font(.system(size: 30, weight: .medium))
                        Spacer()
                        Text(e.id).font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.65)
                    }
                    .foregroundStyle(activa ? .black : .white)
                    .padding(14).llenar(.leading).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .glassEffect(activa ? .regular.tint(.white.opacity(0.92)).interactive() : .clear.tint(.black.opacity(0.16)).interactive(), in: .rect(cornerRadius: 28, style: .continuous))
                .accessibilityAddTraits(activa ? .isSelected : [])
            }
        }
    }
}

struct PiezaLuces: View {
    private let luces = Luces.compartida
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Button { ir(.luces) } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Luces").font(.title3.weight(.bold))
                        Text(luces.resumen).font(.subheadline).opacity(0.8)
                    }.contentShape(.rect)
                }.buttonStyle(.plain)
                Spacer()
                BotonCristal(icono: "power", nombre: luces.encendidas ? "Apagar luces" : "Encender luces", tam: 54, activo: luces.encendidas) {
                    withAnimation(.smooth) { luces.encender(!luces.encendidas) }
                }
            }
            Spacer(minLength: 0)
            Barra(valor: luces.encendidas ? luces.brillo : 0, nombre: "Brillo de las luces", icono: "sun.max.fill", color: Color(hex: luces.color)) {
                luces.poner(brillo: $0)
            }.frame(height: 58)
        }
        .padding(20).llenar().cristal()
    }
}

extension Luces {
    var resumen: String {
        switch conexion {
        case .buscando: "Buscando la tira"
        case .sinPermiso: "Falta el permiso de Bluetooth"
        case .apagado: "Bluetooth apagado"
        case .lista: encendidas ? (escena ?? "Encendidas") + ", \(Int((brillo * 100).rounded())) %" : "Apagadas"
        }
    }
}

struct PiezaTareas: View {
    var filas = 3
    private let a = Agenda.compartida
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { ir(.tareas) } label: {
                HStack {
                    Text("Tareas").font(.title3.weight(.bold))
                    Spacer()
                    if let e = a.proximo { Text("\(e.inicio, format: .dateTime.hour().minute())  \(e.titulo)").font(.subheadline).opacity(0.8).lineLimit(1) }
                }.contentShape(.rect)
            }.buttonStyle(.plain)
            if a.tareas.isEmpty {
                Text(a.permiso == false ? "Permite Recordatorios en Ajustes para ver tus tareas" : "Nada pendiente").opacity(0.8)
            }
            ForEach(a.tareas.prefix(filas)) { FilaTarea(tarea: $0) }
            Spacer(minLength: 0)
        }
        .padding(20).llenar(.topLeading).cristal()
    }
}

struct FilaTarea: View {
    let tarea: Tarea
    var grande = false
    var body: some View {
        Button { withAnimation(.snappy) { Agenda.compartida.completar(tarea) } } label: {
            HStack(spacing: 12) {
                Image(systemName: tarea.hecha ? "checkmark.circle.fill" : "circle").font(grande ? .title : .title3)
                    .contentTransition(.symbolEffect(.replace))
                Text(tarea.titulo).font(grande ? .title3 : .body).strikethrough(tarea.hecha).lineLimit(grande ? 3 : 1)
                Spacer(minLength: 8)
                if grande, let f = tarea.fecha {
                    Text(f, format: .dateTime.day().month()).font(.subheadline).foregroundStyle(f < .now ? Color.orange : .white.opacity(0.75))
                }
            }
            .opacity(tarea.hecha ? 0.6 : 1).frame(minHeight: grande ? 52 : 28).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Completar \(tarea.titulo)")
    }
}
