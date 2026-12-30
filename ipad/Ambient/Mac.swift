import Network
import SwiftUI

/// Encuentra el Mac en el wifi, se conecta con el código y controla su música.
@MainActor @Observable
final class Mac {
    static let compartido = Mac()
    enum Conexion: Equatable { case sinCodigo, buscando, conectando, listo, codigoIncorrecto }

    private(set) var conexion = Conexion.sinCodigo
    private(set) var nombre = "tu Mac"
    private(set) var estado = EstadoMac()
    private(set) var portada: UIImage?
    var codigo: String { UserDefaults.standard.string(forKey: "codigoMac") ?? "" }

    @ObservationIgnored private var medido = Date()
    @ObservationIgnored private var buscador: NWBrowser?
    @ObservationIgnored private var enlace: NWConnection?
    @ObservationIgnored private var reintento: Task<Void, Never>?
    @ObservationIgnored private var volumenPendiente: Task<Void, Never>?

    var hayCancion: Bool { conexion == .listo && !estado.titulo.isEmpty }

    func posicion(_ ahora: Date = .now) -> Double {
        let p = estado.posicion + (estado.sonando ? ahora.timeIntervalSince(medido) : 0)
        return estado.duracion > 0 ? min(max(p, 0), estado.duracion) : max(p, 0)
    }

    func guardar(codigo: String) {
        UserDefaults.standard.set(Enlace.limpiar(codigo), forKey: "codigoMac")
        iniciar()
    }

    func iniciar() {
        if Demo.activa { ponerDemo(); return }
        reintento?.cancel()
        enlace?.cancel(); enlace = nil
        buscador?.cancel(); buscador = nil
        guard !codigo.isEmpty else { conexion = .sinCodigo; return }
        conexion = .buscando
        let b = NWBrowser(for: .bonjour(type: Enlace.servicio, domain: nil), using: NWParameters())
        b.browseResultsChangedHandler = { [weak self] encontrados, _ in
            let destino = encontrados.first?.endpoint
            Task { @MainActor in if let destino { self?.conectar(destino) } }
        }
        b.start(queue: .main)
        buscador = b
    }

    /// Al volver a la app: solo si la conexión se perdió.
    func reanudar() { if conexion != .listo, conexion != .conectando { iniciar() } }

    private func conectar(_ destino: NWEndpoint) {
        guard enlace == nil else { return }
        if case .service(let n, _, _, _) = destino { nombre = n }
        conexion = .conectando
        let c = NWConnection(to: destino, using: Enlace.parametros(codigo: codigo))
        enlace = c
        c.stateUpdateHandler = { [weak self] s in
            Task { @MainActor in
                guard let self, self.enlace === c else { return }
                switch s {
                case .ready:
                    self.conexion = .listo
                    Enlace.recibir(de: c) { m in Task { @MainActor in self.llego(m) } }
                case .failed(let e), .waiting(let e):
                    var malCodigo = false
                    if case .tls = e { malCodigo = true }
                    self.perdido(malCodigo ? .codigoIncorrecto : .buscando)
                case .cancelled: self.perdido(.buscando)
                default: break
                }
            }
        }
        c.start(queue: .main)
    }

    private func perdido(_ c: Conexion) {
        enlace?.cancel(); enlace = nil
        conexion = c
        estado = EstadoMac(); portada = nil
        reintento?.cancel()
        reintento = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self else { return }
            let antes = self.conexion
            self.iniciar()
            // No borra el aviso de código incorrecto hasta que de verdad conecte.
            if antes == .codigoIncorrecto { self.conexion = antes }
        }
    }

    private func llego(_ m: Mensaje) {
        switch m {
        case .estado(let e):
            medido = .now
            withAnimation(.smooth) { estado = e }
        case .portada(_, let jpeg):
            let imagen = jpeg.flatMap(UIImage.init(data:))
            withAnimation(.smooth(duration: 0.6)) { portada = imagen }
        case .orden: break
        }
    }

    // MARK: - Órdenes: se ven al instante y el Mac confirma después

    private func mandar(_ o: Orden) { if let enlace { Enlace.enviar(.orden(o), por: enlace) } }

    func reproducirPausar() {
        estado.posicion = posicion(); medido = .now
        estado.sonando.toggle()
        mandar(.reproducirPausar)
    }
    func siguiente() { mandar(.siguiente) }
    func anterior() { mandar(.anterior) }
    func saltar(_ s: Double) { estado.posicion = s; medido = .now; mandar(.saltar(s)) }
    func favorita() { estado.favorita.toggle(); mandar(.favorita) }
    func aleatorio() { estado.aleatorio.toggle(); mandar(.aleatorio) }
    func repetir() { mandar(.repetir) }
    func playlist(_ n: String) { mandar(.playlist(n)) }
    func abrirMusica() { mandar(.abrirMusica) }
    func volumen(_ v: Double) {
        estado.volumen = v
        guard volumenPendiente == nil else { return }
        volumenPendiente = Task {
            try? await Task.sleep(for: .milliseconds(70))
            volumenPendiente = nil
            mandar(.volumen(estado.volumen))
        }
    }

    private func ponerDemo() {
        conexion = .listo; nombre = "MacBook"
        estado = EstadoMac(titulo: "Canción de prueba", artista: "Artista", album: "Álbum", sonando: true,
                           posicion: 74, duracion: 213, volumen: 0.6, favorita: true, repetir: "all", portada: 1,
                           playlists: ["Favoritas", "Para trabajar", "Viaje", "Entrenar", "Domingo", "Dormir"], musicaAbierta: true)
        portada = Demo.portada()
    }
}
