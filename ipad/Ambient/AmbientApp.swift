import SwiftUI

@main
struct AmbientApp: App {
    var body: some Scene {
        WindowGroup {
            Raiz()
                .preferredColorScheme(.dark)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
        }
    }
}

enum Ajuste: Hashable { case ciudad }
enum Pagina: String, CaseIterable { case inicio, musica, luces, tareas, tiempo }

@MainActor @Observable
final class Navegacion {
    static let compartida = Navegacion()
    var pagina = Pagina(rawValue: Demo.pagina) ?? .inicio
    var reposo = Demo.pagina == "reposo" || Demo.pagina == "noche"
    /// De noche el reposo es negro, con la hora en un rojo tenue.
    var noche = Demo.pagina == "noche"
    var ajustes = Demo.pagina == "ajustes" || Demo.pagina == "ciudad"
    /// Lo que hay abierto dentro de Ajustes.
    var ruta: [Ajuste] = Demo.pagina == "ciudad" ? [.ciudad] : []
    @ObservationIgnored var ultimoToque = Date.now

    func elegirCiudad() { ruta = [.ciudad]; ajustes = true }
    func descansar(noche: Bool = false) { withAnimation(.smooth(duration: 0.7)) { self.noche = noche; reposo = true } }
    func despertar() { ultimoToque = .now; withAnimation(.smooth(duration: 0.45)) { reposo = false; noche = false } }
}

struct Raiz: View {
    @Bindable private var nav = Navegacion.compartida
    private let luces = Luces.compartida, reloj = Temporizador.compartido
    @Environment(\.scenePhase) private var fase
    @AppStorage("reposo.minutos") private var minutos = 3

    var body: some View {
        ZStack {
            Fondo(color: luces.encendidas ? luces.color : nil, brillo: luces.brillo)
            if nav.reposo {
                Reposo().transition(.opacity)
            } else {
                VStack(spacing: 14) {
                    Group {
                        switch nav.pagina {
                        case .inicio: Inicio()
                        case .musica: PaginaMusica()
                        case .luces: PaginaLuces()
                        case .tareas: PaginaTareas()
                        case .tiempo: PaginaTiempo()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                    Dock()
                }
                .padding(.horizontal, 26).padding(.top, 26).padding(.bottom, 14)
                .transition(.opacity)
            }
            if reloj.sonando { AvisoTiempo().transition(.scale(scale: 0.9).combined(with: .opacity)) }
        }
        .ignoresSafeArea()
        .fontDesign(.rounded)
        .background(VigiaDeToques { nav.ultimoToque = .now })
        .sheet(isPresented: $nav.ajustes, onDismiss: { nav.ruta = [] }) { Ajustes() }
        .task { await Agenda.compartida.iniciar() }
        .task { await Clima.compartido.mantener() }
        .task {
            UIApplication.shared.isIdleTimerDisabled = true
            Demo.girar()
            luces.iniciar()
            Mac.compartido.iniciar()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                if minutos > 0, !nav.reposo, !nav.ajustes, !reloj.sonando,
                   Date.now.timeIntervalSince(nav.ultimoToque) > Double(minutos) * 60 { nav.descansar() }
            }
        }
        .onChange(of: fase) { _, f in
            if f == .active { Mac.compartido.reanudar(); Task { await Agenda.compartida.leer() } }
        }
        .onChange(of: nav.noche) { _, n in Pantalla.atenuar(n) }
    }
}

/// Baja el brillo del iPad en modo noche y lo devuelve al salir.
@MainActor enum Pantalla {
    private static var antes: CGFloat?
    static func atenuar(_ si: Bool) {
        guard let p = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen else { return }
        if si { if antes == nil { antes = p.brightness }; p.brightness = 0.04 }
        else if let a = antes { p.brightness = a; antes = nil }
    }
}

/// Se entera de cada toque sin quitárselo a los botones.
private struct VigiaDeToques: UIViewRepresentable {
    let toque: @MainActor () -> Void

    final class Gesto: UIGestureRecognizer {
        var toque: (@MainActor () -> Void)?
        override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent) { toque?(); state = .failed }
    }
    final class Vista: UIView {
        let gesto = Gesto()
        override func didMoveToWindow() {
            super.didMoveToWindow()
            gesto.cancelsTouchesInView = false
            window?.addGestureRecognizer(gesto)
        }
    }
    func makeUIView(context: Context) -> Vista { let v = Vista(); v.gesto.toque = toque; return v }
    func updateUIView(_ v: Vista, context: Context) {}
}
