import SwiftUI

// MARK: - Música

struct Portada: View {
    var radio: CGFloat = 24
    private let mac = Mac.compartido
    var body: some View {
        ZStack {
            Rectangle().fill(.white.opacity(0.14))
            if let p = mac.portada { Image(uiImage: p).resizable().scaledToFill() }
            else { Image(systemName: "music.note").font(.system(size: 54)).opacity(0.5) }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: radio, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
        .accessibilityHidden(true)
    }
}

/// La portada muy desenfocada, como en NotchWidgets.
struct FondoPortada: View {
    var body: some View {
        Color.clear.overlay {
            if let p = Mac.compartido.portada { Image(uiImage: p).resizable().scaledToFill().blur(radius: 44, opaque: true).opacity(0.62) }
        }
        .overlay(.black.opacity(0.22)).clipped()
    }
}

struct Progreso: View {
    private let mac = Mac.compartido
    @State private var arrastre: Double?
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { t in
            let total = max(mac.estado.duracion, 1), p = arrastre ?? mac.posicion(t.date)
            VStack(spacing: 6) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.25))
                        Capsule().fill(.white).frame(width: max(8, g.size.width * p / total))
                    }
                    .frame(height: arrastre == nil ? 8 : 14).frame(maxHeight: .infinity)
                    .contentShape(.rect)
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { arrastre = min(max($0.location.x / g.size.width, 0), 1) * total }
                        .onEnded { _ in if let a = arrastre { mac.saltar(a) }; arrastre = nil })
                }.frame(height: 24)
                HStack { Text(Self.texto(p)); Spacer(); Text("-" + Self.texto(total - p)) }
                    .font(.footnote.weight(.medium)).monospacedDigit().opacity(0.75)
            }
        }
        .animation(.snappy(duration: 0.2), value: arrastre == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Avance de la canción")
    }
    static func texto(_ s: Double) -> String { let n = Int(max(s, 0)); return String(format: "%d:%02d", n / 60, n % 60) }
}

struct ControlesMusica: View {
    var tam: CGFloat = 64
    private let mac = Mac.compartido
    var body: some View {
        HStack(spacing: tam * 0.4) {
            BotonCristal(icono: "backward.fill", nombre: "Anterior", tam: tam) { mac.anterior() }
            BotonCristal(icono: mac.estado.sonando ? "pause.fill" : "play.fill", nombre: mac.estado.sonando ? "Pausar" : "Reproducir", tam: tam * 1.2) { mac.reproducirPausar() }
            BotonCristal(icono: "forward.fill", nombre: "Siguiente", tam: tam) { mac.siguiente() }
        }
    }
}

struct SinMusica: View {
    private let mac = Mac.compartido
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: mac.conexion == .listo ? "music.note" : "macbook").font(.system(size: 52, weight: .light))
            Text(titulo).font(.title2.weight(.bold))
            Text(detalle).opacity(0.8).multilineTextAlignment(.center)
            if let b = boton {
                Button(b.0, action: b.1).font(.headline).padding(.horizontal, 24).frame(height: 52)
                    .buttonStyle(.plain).glassEffect(.clear.tint(.white.opacity(0.18)).interactive(), in: .capsule).padding(.top, 8)
            }
        }
        .frame(maxWidth: 380).llenar()
    }
    private var titulo: String {
        switch mac.conexion {
        case .sinCodigo: "Conecta tu Mac"
        case .buscando: "Buscando tu Mac"
        case .conectando: "Conectando con \(mac.nombre)"
        case .codigoIncorrecto: "El código no coincide"
        case .listo: mac.estado.faltaPermiso ? "Falta un permiso en el Mac" : "No suena nada"
        }
    }
    private var detalle: String {
        switch mac.conexion {
        case .sinCodigo: "Controla desde aquí la música que suena en tu MacBook."
        case .buscando: "Abre NotchWidgets y activa «Control desde el iPad». Los dos deben estar en el mismo wifi."
        case .conectando: "Un momento."
        case .codigoIncorrecto: "Revisa el código en el menú de NotchWidgets."
        case .listo: mac.estado.faltaPermiso ? "Permite que NotchWidgets controle Música." : "Elige una playlist o dale a reproducir."
        }
    }
    private var boton: (String, () -> Void)? {
        switch mac.conexion {
        case .sinCodigo, .codigoIncorrecto: ("Escribir código", { Navegacion.compartida.ajustes = true })
        case .listo where !mac.estado.faltaPermiso:
            mac.estado.musicaAbierta ? ("Reproducir", { mac.reproducirPausar() }) : ("Abrir Música", { mac.abrirMusica() })
        default: nil
        }
    }
}

struct PaginaMusica: View {
    private let mac = Mac.compartido
    var body: some View {
        GeometryReader { g in
            let ancho = g.size.width > g.size.height
            let forma = ancho ? AnyLayout(HStackLayout(spacing: 16)) : AnyLayout(VStackLayout(spacing: 16))
            forma {
                Group { if mac.hayCancion { reproductor(ancho) } else { SinMusica() } }
                    .padding(28).llenar()
                    .background { if mac.hayCancion { FondoPortada().clipShape(.rect(cornerRadius: 40, style: .continuous)) } }
                    .cristal(40, tinte: .black.opacity(0.1))
                if mac.conexion == .listo, !mac.estado.playlists.isEmpty {
                    listas.frame(width: ancho ? 270 : nil, height: ancho ? nil : 260)
                }
            }
        }
    }

    private func reproductor(_ ancho: Bool) -> some View {
        let forma = ancho ? AnyLayout(HStackLayout(spacing: 30)) : AnyLayout(VStackLayout(spacing: 24))
        return forma {
            Portada(radio: 28).frame(maxWidth: 330)
            VStack(spacing: 20) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(mac.estado.titulo).font(.title.weight(.bold)).lineLimit(2)
                        Text(mac.estado.artista).font(.title3).opacity(0.85).lineLimit(1)
                        Text(mac.estado.album).opacity(0.65).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    BotonCristal(icono: mac.estado.favorita ? "star.fill" : "star", nombre: "Favorita", tam: 46) { mac.favorita() }
                }
                Progreso()
                ControlesMusica(tam: 66)
                HStack(spacing: 14) {
                    BotonCristal(icono: "shuffle", nombre: "Aleatorio", tam: 46, activo: mac.estado.aleatorio) { mac.aleatorio() }
                    Barra(valor: mac.estado.volumen, nombre: "Volumen de Música", icono: "speaker.wave.2.fill") { mac.volumen($0) }.frame(height: 46)
                    BotonCristal(icono: mac.estado.repetir == "one" ? "repeat.1" : "repeat", nombre: "Repetir", tam: 46, activo: mac.estado.repetir != "off") { mac.repetir() }
                }
            }
        }
    }

    private var listas: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Playlists").font(.title3.weight(.bold)).padding(.bottom, 6)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(mac.estado.playlists, id: \.self) { n in
                        Button { mac.playlist(n) } label: {
                            Label(n, systemImage: "music.note.list").lineLimit(1).frame(minHeight: 50).llenar(.leading).contentShape(.rect)
                        }.buttonStyle(.plain)
                    }
                }
            }.scrollIndicators(.hidden)
        }
        .padding(22).llenar(.topLeading).cristal(40)
    }
}

// MARK: - Luces

struct PaginaLuces: View {
    private let luces = Luces.compartida
    private let colores: [(String, UInt32)] = [
        ("Blanco", 0xFFFFFF), ("Cálido", 0xFFB060), ("Naranja", 0xFF7A1A), ("Rojo", 0xFF1E1E), ("Rosa", 0xFF3C8E), ("Morado", 0xA02BFF),
        ("Violeta", 0x5A2BFF), ("Azul", 0x1E50FF), ("Celeste", 0x20B4FF), ("Turquesa", 0x14E0C0), ("Verde", 0x28E040), ("Lima", 0xB4F020)]

    var body: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 14) {
                    VStack(alignment: .leading) {
                        Text("Luces").font(.largeTitle.weight(.bold))
                        Text(luces.resumen).font(.title3).opacity(0.8)
                    }
                    Spacer()
                    ColorPicker("Otro color", selection: Binding(get: { Color(hex: luces.color) }, set: { luces.poner(color: $0.hex) }), supportsOpacity: false)
                        .labelsHidden().scaleEffect(1.5).padding(.trailing, 12)
                    BotonCristal(icono: "power", nombre: luces.encendidas ? "Apagar luces" : "Encender luces", tam: 66, activo: luces.encendidas) {
                        withAnimation(.smooth) { luces.encender(!luces.encendidas) }
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 6), spacing: 14) {
                    ForEach(colores, id: \.1) { n, c in
                        Button { withAnimation(.smooth) { luces.poner(color: c) } } label: {
                            Circle().fill(Color(hex: c).gradient)
                                .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1))
                                .padding(5)
                                .overlay { if luces.encendidas, luces.color == c { Circle().strokeBorder(.white, lineWidth: 3) } }
                                .frame(maxWidth: 88, maxHeight: 88)
                        }.buttonStyle(Encoger()).accessibilityLabel(n)
                    }
                }.frame(maxHeight: .infinity)
                Barra(valor: luces.encendidas ? luces.brillo : 0, nombre: "Brillo de las luces", icono: "sun.max.fill", color: Color(hex: luces.color)) {
                    luces.poner(brillo: $0)
                }.frame(height: 76)
            }
            .padding(28).llenar().cristal(40)
            PiezaEscenas().frame(height: 128)
        }
    }
}

extension Color {
    var hex: UInt32 {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        func n(_ v: CGFloat) -> UInt32 { UInt32((min(max(v, 0), 1) * 255).rounded()) }
        return n(r) << 16 | n(g) << 8 | n(b)
    }
}

// MARK: - Tareas

struct PaginaTareas: View {
    private let a = Agenda.compartida
    @State private var nueva = ""
    @FocusState private var escribiendo: Bool
    @Environment(\.openURL) private var abrir

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Tareas").font(.largeTitle.weight(.bold))
                Spacer()
                if let e = a.proximo {
                    Text("Sigue \(e.titulo), \(e.inicio, format: .dateTime.weekday(.wide).hour().minute())").opacity(0.8).lineLimit(1)
                }
            }
            if a.permiso == false {
                Text("Ambient muestra tus Recordatorios, los mismos del iPhone y el Mac.").font(.title3)
                Button("Abrir Ajustes") { abrir(URL(string: UIApplication.openSettingsURLString)!) }
                    .font(.headline).padding(.horizontal, 24).frame(height: 52).buttonStyle(.plain)
                    .glassEffect(.clear.tint(.white.opacity(0.18)).interactive(), in: .capsule)
                Spacer()
            } else {
                HStack(spacing: 12) {
                    TextField("Nueva tarea", text: $nueva).font(.title3).focused($escribiendo).submitLabel(.done).onSubmit(agregar)
                        .padding(.horizontal, 22).frame(height: 58).background(.black.opacity(0.22), in: .capsule)
                    BotonCristal(icono: "plus", nombre: "Agregar tarea", tam: 58, accion: agregar)
                }
                ScrollView {
                    LazyVStack(spacing: 2) { ForEach(a.tareas) { FilaTarea(tarea: $0, grande: true) } }
                    if a.tareas.isEmpty { Text("Nada pendiente").font(.title3).opacity(0.75).padding(.top, 40) }
                }.scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            }
        }
        .padding(28).llenar(.topLeading).cristal(40)
    }
    private func agregar() { if nueva.isEmpty { escribiendo = true } else { a.agregar(nueva); nueva = "" } }
}

// MARK: - Temporizador

struct PaginaTiempo: View {
    private let t = Temporizador.compartido
    @State private var minutos = 10
    var body: some View {
        VStack(spacing: 26) {
            if let fin = t.fin {
                TimelineView(.periodic(from: .now, by: 0.25)) { c in
                    let falta = max(fin.timeIntervalSince(c.date), 0)
                    ZStack {
                        Circle().stroke(.white.opacity(0.15), lineWidth: 18)
                        Circle().trim(from: 0, to: falta / max(t.total, 1)).stroke(.orange, style: .init(lineWidth: 18, lineCap: .round)).rotationEffect(.degrees(-90))
                        Text(Progreso.texto(falta.rounded(.up))).font(.system(size: 88, weight: .semibold, design: .rounded)).monospacedDigit()
                    }.frame(maxWidth: 380, maxHeight: 380)
                }
                Button("Cancelar") { withAnimation { t.parar() } }.font(.title3.weight(.semibold)).padding(.horizontal, 34).frame(height: 62)
                    .buttonStyle(.plain).glassEffect(.clear.interactive(), in: .capsule)
            } else {
                Text("\(minutos) min").font(.system(size: 110, weight: .semibold, design: .rounded)).contentTransition(.numericText())
                HStack(spacing: 14) {
                    BotonCristal(icono: "minus", nombre: "Un minuto menos", tam: 62) { withAnimation { minutos = max(1, minutos - 1) } }
                    ForEach([5, 10, 15, 25, 45, 60], id: \.self) { m in
                        Button { withAnimation { minutos = m } } label: {
                            Text("\(m)").font(.title2.weight(.semibold)).foregroundStyle(minutos == m ? .black : .white).frame(width: 74, height: 62).contentShape(.rect)
                        }.buttonStyle(.plain)
                            .glassEffect(minutos == m ? .regular.tint(.white).interactive() : .clear.interactive(), in: .capsule)
                            .accessibilityLabel("\(m) minutos")
                    }
                    BotonCristal(icono: "plus", nombre: "Un minuto más", tam: 62) { withAnimation { minutos = min(180, minutos + 1) } }
                }
                Button("Empezar") { withAnimation { t.empezar(minutos) } }.font(.title2.weight(.bold)).foregroundStyle(.black).padding(.horizontal, 48).frame(height: 70)
                    .buttonStyle(.plain).glassEffect(.regular.tint(.orange).interactive(), in: .capsule)
            }
        }
        .padding(28).llenar().cristal(40)
    }
}

struct AvisoTiempo: View {
    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: "bell.and.waves.left.and.right.fill").font(.system(size: 60)).symbolEffect(.wiggle, options: .repeating)
            Text("Terminó el temporizador").font(.title.weight(.bold))
            Button("Listo") { withAnimation { Temporizador.compartido.parar() } }.font(.title2.weight(.bold)).foregroundStyle(.black)
                .padding(.horizontal, 60).frame(height: 70).buttonStyle(.plain).glassEffect(.regular.tint(.white).interactive(), in: .capsule)
        }
        .padding(50).cristal(48, tinte: .black.opacity(0.45))
    }
}

// MARK: - Reposo

struct Reposo: View {
    private let nav = Navegacion.compartida, clima = Clima.compartido, mac = Mac.compartido
    var body: some View {
        TimelineView(.everyMinute) { t in
            let hora = t.date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
            GeometryReader { g in
                ZStack {
                    if nav.noche { Color.black }
                    VStack(spacing: 0) {
                        Text(t.date, format: .dateTime.weekday(.wide).day().month(.wide)).font(.title.weight(.semibold))
                        if nav.noche {
                            FormaDeTexto(texto: hora).fill(Color(hex: 0x7A2A12)).frame(height: g.size.height * 0.4).padding(.vertical, 28)
                        } else {
                            Color.clear.glassEffect(.clear.tint(.white.opacity(0.22)), in: FormaDeTexto(texto: hora))
                                .frame(height: g.size.height * 0.5).padding(.vertical, 28)
                        }
                        if !nav.noche {
                            HStack(spacing: 34) {
                                if let c = clima.grados { Label { Text("\(c)° \(clima.texto)") } icon: { Image(systemName: clima.icono).symbolRenderingMode(.multicolor) } }
                                if mac.hayCancion, mac.estado.sonando { Label("\(mac.estado.titulo), \(mac.estado.artista)", systemImage: "music.note").lineLimit(1) }
                            }.font(.title2.weight(.medium))
                        }
                    }
                    .foregroundStyle(nav.noche ? Color(hex: 0x7A2A12) : .white)
                    .padding(50)
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .contentShape(.rect)
        .onTapGesture { nav.despertar() }
        .accessibilityAddTraits(.isButton).accessibilityHint("Vuelve al panel")
    }
}

// MARK: - Ajustes

struct Ajustes: View {
    private let mac = Mac.compartido, clima = Clima.compartido
    @Bindable private var luces = Luces.compartida
    @State private var codigo = Mac.compartido.codigo
    @Bindable private var nav = Navegacion.compartida
    @AppStorage("reposo.minutos") private var minutos = 3
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        NavigationStack(path: $nav.ruta) {
            Form {
                Section {
                    HStack {
                        TextField("Código", text: $codigo).textInputAutocapitalization(.characters).autocorrectionDisabled().monospaced().onSubmit { mac.guardar(codigo: codigo) }
                        Button("Conectar") { mac.guardar(codigo: codigo) }.disabled(Enlace.limpiar(codigo).count != 8)
                    }
                    LabeledContent("Estado", value: estadoMac)
                } header: { Text("Mac") } footer: { Text("En tu Mac, abre el menú de NotchWidgets y activa «Control desde el iPad» para ver el código.") }
                Section {
                    NavigationLink(value: Ajuste.ciudad) { LabeledContent("Ciudad", value: clima.lugar?.nombre ?? "Elegir") }
                } header: { Text("Clima") } footer: { Text("Datos de [Open-Meteo](https://open-meteo.com/).") }
                Section {
                    LabeledContent("Estado", value: luces.resumen)
                    Toggle("Usar comandos del modo B", isOn: $luces.modoB)
                    Button("Buscar la tira de nuevo") { luces.buscarDeNuevo() }
                } header: { Text("Luces") } footer: { Text("Activa el modo B solo si la tira conecta pero no responde. Mientras Ambient esté conectada, ni Bluefy ni Lotus Lantern pueden usar las luces.") }
                Section("Reposo") {
                    Picker("Mostrar el reloj tras", selection: $minutos) {
                        Text("1 minuto").tag(1); Text("3 minutos").tag(3); Text("10 minutos").tag(10); Text("Nunca").tag(0)
                    }
                }
            }
            .navigationTitle("Ajustes").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { cerrar() } } }
            .navigationDestination(for: Ajuste.self) { _ in ElegirCiudad() }
        }
        .preferredColorScheme(.dark)
    }

    private var estadoMac: String {
        switch mac.conexion {
        case .sinCodigo: "Sin conectar"
        case .buscando: "Buscando en el wifi"
        case .conectando: "Conectando"
        case .listo: "Conectado a \(mac.nombre)"
        case .codigoIncorrecto: "Código incorrecto"
        }
    }
}

/// Busca mientras escribes. Los resultados salen arriba, donde el teclado no los tapa.
struct ElegirCiudad: View {
    @State private var texto = Demo.ciudad
    @State private var lugares: [Lugar] = []
    @State private var aviso = ""
    @FocusState private var escribiendo: Bool

    var body: some View {
        Form {
            Section {
                TextField("Nombre de la ciudad", text: $texto).focused($escribiendo).autocorrectionDisabled().submitLabel(.search)
            }
            if !aviso.isEmpty { Text(aviso).foregroundStyle(.secondary) }
            if !lugares.isEmpty {
                Section("Toca la tuya") {
                    ForEach(lugares) { l in
                        Button { Clima.compartido.elegir(l); Navegacion.compartida.ajustes = false } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l.nombre).font(.body.weight(.semibold)).foregroundStyle(.white)
                                Text(l.detalle).font(.footnote).foregroundStyle(.white.opacity(0.65))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                        }
                    }
                }
            }
        }
        .navigationTitle("Ciudad").navigationBarTitleDisplayMode(.inline)
        .onAppear { escribiendo = true }
        .task(id: texto) { await buscar() }
    }

    private func buscar() async {
        // Solo el nombre: el buscador no entiende «Bogotá, Colombia».
        let nombre = (texto.split(separator: ",").first ?? "").trimmingCharacters(in: .whitespaces)
        guard nombre.count > 1 else { lugares = []; aviso = ""; return }
        do {
            try await Task.sleep(for: .milliseconds(300))
            let r = try await Clima.buscar(nombre)
            guard !Task.isCancelled else { return }
            lugares = r; aviso = r.isEmpty ? "No encontré esa ciudad" : ""
        } catch {
            guard !Task.isCancelled else { return }
            lugares = []; aviso = "No se pudo buscar. Revisa la conexión."
        }
    }
}
