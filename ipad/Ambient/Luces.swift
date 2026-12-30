import CoreBluetooth
import SwiftUI

struct Escena: Identifiable, Equatable {
    let id: String, icono: String, color: UInt32, brillo: Double
    static let todas = [
        Escena(id: "Concentración", icono: "lightbulb.max.fill", color: 0xFFFFFF, brillo: 1),
        Escena(id: "Relajarme", icono: "sun.horizon.fill", color: 0xFF9A3C, brillo: 0.55),
        Escena(id: "Película", icono: "popcorn.fill", color: 0x5A2BFF, brillo: 0.2),
        Escena(id: "Dormir", icono: "moon.stars.fill", color: 0xFF4A00, brillo: 0.06),
    ]
}

/// La tira BLEDOM, por Bluetooth y sin Lotus Lantern.
@MainActor @Observable
final class Luces: NSObject {
    static let compartida = Luces()
    enum Conexion: Equatable { case buscando, lista, sinPermiso, apagado }

    private(set) var conexion = Conexion.buscando
    private(set) var encendidas = UserDefaults.standard.bool(forKey: "luces.encendidas")
    private(set) var color = UInt32(UserDefaults.standard.object(forKey: "luces.color") as? Int ?? 0xFFB060)
    private(set) var brillo = UserDefaults.standard.object(forKey: "luces.brillo") as? Double ?? 1
    private(set) var escena: String? = UserDefaults.standard.string(forKey: "luces.escena")
    /// Hay dos variantes de comandos para esta familia de tiras.
    var modoB = UserDefaults.standard.bool(forKey: "luces.modoB") {
        didSet { UserDefaults.standard.set(modoB, forKey: "luces.modoB") }
    }

    private static let servicio = CBUUID(string: "FFF0"), canal = CBUUID(string: "FFF3")
    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var tira: CBPeripheral?
    @ObservationIgnored private var salida: CBCharacteristic?
    /// Solo la orden más reciente de cada tipo, en orden: así arrastrar un control no satura la tira.
    @ObservationIgnored private var cola: [(tipo: String, bytes: [UInt8], hora: Date)] = []
    @ObservationIgnored private var enviando = false

    func iniciar() {
        if Demo.activa { conexion = .lista; aplicar(Escena.todas[Demo.escena]); return }
        guard central == nil else { return }
        central = CBCentralManager(delegate: self, queue: .main)
    }

    // MARK: - Órdenes

    func encender(_ si: Bool) {
        encendidas = si
        if !si { escena = nil }
        let b: [UInt8] = si ? [0x7e, modoB ? 0 : 4, 4, 0xf0, 0, 1, 0xff, 0, 0xef]
                            : [0x7e, modoB ? 0 : 4, 4, 0, 0, 0, 0xff, 0, 0xef]
        encolar("poder", b)
    }

    func poner(color c: UInt32) {
        if !encendidas { encender(true) }
        escena = nil
        enviar(color: c)
    }

    func poner(brillo v: Double) {
        if !encendidas { encender(true) }
        escena = nil
        enviar(brillo: v)
    }

    func aplicar(_ e: Escena) {
        encender(true)
        enviar(color: e.color)
        enviar(brillo: e.brillo)
        escena = e.id
        guardar()
    }

    private func enviar(color c: UInt32) {
        color = c
        let r = UInt8(c >> 16 & 0xff), g = UInt8(c >> 8 & 0xff), b = UInt8(c & 0xff)
        encolar("color", [0x7e, modoB ? 0 : 7, 5, 3, r, g, b, modoB ? 0 : 0x10, 0xef])
    }

    private func enviar(brillo v: Double) {
        brillo = min(max(v, 0.01), 1)
        let n = UInt8((brillo * 100).rounded())
        encolar("brillo", modoB ? [0x7e, 0, 1, n, 0xff, 0, 0xff, 0, 0xef] : [0x7e, 4, 1, n, 1, 0xff, 2, 1, 0xef])
    }

    private func guardar() {
        let d = UserDefaults.standard
        d.set(encendidas, forKey: "luces.encendidas"); d.set(Int(color), forKey: "luces.color")
        d.set(brillo, forKey: "luces.brillo"); d.set(escena, forKey: "luces.escena")
    }

    private func encolar(_ tipo: String, _ bytes: [UInt8]) {
        cola.removeAll { $0.tipo == tipo }
        cola.append((tipo, bytes, .now))
        vaciar()
    }

    private func vaciar() {
        guard !enviando, salida != nil, !cola.isEmpty else { return }
        enviando = true
        Task {
            while !cola.isEmpty, let tira, let salida, tira.state == .connected {
                let o = cola.removeFirst()
                // Una orden dada sin conexión no debe llegar por sorpresa mucho después.
                if Date.now.timeIntervalSince(o.hora) > 15 { continue }
                tira.writeValue(Data(o.bytes), for: salida,
                                type: salida.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse)
                try? await Task.sleep(for: .milliseconds(45))
            }
            enviando = false
            guardar()
        }
    }

    /// Olvida la tira guardada y busca de nuevo.
    func buscarDeNuevo() {
        UserDefaults.standard.removeObject(forKey: "luces.tira")
        if let tira { central?.cancelPeripheralConnection(tira) }
        tira = nil; salida = nil
        buscar()
    }

    private func buscar() {
        guard let central, central.state == .poweredOn else { return }
        conexion = .buscando
        if let s = UserDefaults.standard.string(forKey: "luces.tira"), let id = UUID(uuidString: s),
           let p = central.retrievePeripherals(withIdentifiers: [id]).first {
            conectar(p)
        } else {
            central.scanForPeripherals(withServices: nil)
        }
    }

    private func conectar(_ p: CBPeripheral) {
        central?.stopScan()
        tira = p
        p.delegate = self
        // Sin límite de tiempo: si la tira está lejos o apagada, conecta sola cuando vuelva.
        central?.connect(p)
    }
}

extension Luces: @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        switch c.state {
        case .poweredOn: buscar()
        case .unauthorized: conexion = .sinPermiso
        case .poweredOff, .unsupported: conexion = .apagado; salida = nil
        default: break
        }
    }

    func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral, advertisementData ad: [String: Any], rssi: NSNumber) {
        let n = (p.name ?? ad[CBAdvertisementDataLocalNameKey] as? String ?? "").uppercased()
        guard tira == nil, n.contains("BLEDOM") || n.hasPrefix("ELK-") || n.hasPrefix("MELK") else { return }
        conectar(p)
    }

    func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        UserDefaults.standard.set(p.identifier.uuidString, forKey: "luces.tira")
        p.discoverServices([Self.servicio])
    }

    func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) { perdida(p) }
    func centralManager(_ c: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) { perdida(p) }

    private func perdida(_ p: CBPeripheral) {
        guard p === tira else { return }
        salida = nil; conexion = .buscando
        central?.connect(p)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        for s in p.services ?? [] where s.uuid == Self.servicio { p.discoverCharacteristics([Self.canal], for: s) }
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        guard let c = s.characteristics?.first(where: { $0.uuid == Self.canal }) else { return }
        salida = c
        withAnimation { conexion = .lista }
        vaciar()
    }
}
