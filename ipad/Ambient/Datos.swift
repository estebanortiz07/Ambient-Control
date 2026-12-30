import AudioToolbox
import EventKit
import SwiftUI
import UserNotifications

/// Datos de ejemplo para ver la app sin Mac ni luces: `-demo YES -pagina musica -escena 1`.
enum Demo {
    static let activa = UserDefaults.standard.bool(forKey: "demo")
    static let pagina = UserDefaults.standard.string(forKey: "pagina") ?? ""
    static let ciudad = activa ? UserDefaults.standard.string(forKey: "ciudad") ?? "" : ""
    static let escena = min(max(UserDefaults.standard.integer(forKey: "escena"), 0), 3)
    /// `-horizontal YES`: para capturas en el simulador.
    @MainActor static func girar() {
        guard activa, UserDefaults.standard.bool(forKey: "horizontal") else { return }
        (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
    }
    @MainActor static func portada() -> UIImage {
        let t = CGSize(width: 600, height: 600)
        return UIGraphicsImageRenderer(size: t).image { c in
            let g = CGGradient(colorsSpace: nil, colors: [UIColor.systemTeal.cgColor, UIColor.systemIndigo.cgColor, UIColor.systemOrange.cgColor] as CFArray, locations: [0, 0.5, 1])!
            c.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 600, y: 600), options: [])
            UIColor.white.withAlphaComponent(0.25).setFill()
            c.cgContext.fillEllipse(in: CGRect(x: 330, y: 80, width: 180, height: 180))
        }
    }
}

// MARK: - Clima (Open-Meteo, sin cuenta ni clave)

struct Lugar: Codable, Identifiable, Equatable {
    var nombre: String, detalle: String, lat: Double, lon: Double
    var id: String { "\(lat),\(lon)" }
}

@MainActor @Observable
final class Clima {
    static let compartido = Clima()
    private(set) var lugar: Lugar?
    private(set) var grados: Int?
    private(set) var minima = 0
    private(set) var maxima = 0
    private(set) var lluvia: Int?
    private(set) var texto = ""
    private(set) var icono = "cloud.fill"
    private(set) var fallo = false

    init() {
        lugar = UserDefaults.standard.data(forKey: "lugar").flatMap { try? JSONDecoder().decode(Lugar.self, from: $0) }
        if Demo.activa { lugar = Lugar(nombre: "Ciudad", detalle: "", lat: 0, lon: 0); poner(15, 12, 24, 66, 2, true) }
    }

    func elegir(_ l: Lugar) {
        lugar = l; grados = nil
        UserDefaults.standard.set(try? JSONEncoder().encode(l), forKey: "lugar")
        Task { await actualizar() }
    }

    func mantener() async {
        while !Task.isCancelled {
            await actualizar()
            try? await Task.sleep(for: .seconds(fallo ? 60 : 900))
        }
    }

    private struct Respuesta: Decodable {
        struct Ahora: Decodable { var temperature_2m: Double; var weather_code: Int; var is_day: Int }
        struct Dia: Decodable { var temperature_2m_max: [Double]; var temperature_2m_min: [Double]; var precipitation_probability_max: [Double?] }
        var current: Ahora; var daily: Dia
    }

    func actualizar() async {
        guard let l = lugar, !Demo.activa else { return }
        do {
            let r: Respuesta = try await Self.pedir("https://api.open-meteo.com/v1/forecast", [
                "latitude": "\(l.lat)", "longitude": "\(l.lon)", "current": "temperature_2m,weather_code,is_day",
                "daily": "temperature_2m_max,temperature_2m_min,precipitation_probability_max", "timezone": "auto", "forecast_days": "1"])
            guard l == lugar, let mx = r.daily.temperature_2m_max.first, let mn = r.daily.temperature_2m_min.first else { return }
            fallo = false
            poner(r.current.temperature_2m, mn, mx, r.daily.precipitation_probability_max.first ?? nil, r.current.weather_code, r.current.is_day == 1)
        } catch { fallo = true }
    }

    private func poner(_ t: Double, _ mn: Double, _ mx: Double, _ ll: Double?, _ codigo: Int, _ deDia: Bool) {
        grados = Int(t.rounded()); minima = Int(mn.rounded()); maxima = Int(mx.rounded()); lluvia = ll.map { Int($0.rounded()) }
        (texto, icono) = switch codigo {
        case 0: ("Despejado", deDia ? "sun.max.fill" : "moon.stars.fill")
        case 1, 2: ("Algo nublado", deDia ? "cloud.sun.fill" : "cloud.moon.fill")
        case 3: ("Nublado", "cloud.fill")
        case 45, 48: ("Niebla", "cloud.fog.fill")
        case 51...57: ("Llovizna", "cloud.drizzle.fill")
        case 61...67: ("Lluvia", "cloud.rain.fill")
        case 71...77, 85, 86: ("Nieve", "cloud.snow.fill")
        case 80...82: ("Aguaceros", "cloud.heavyrain.fill")
        default: ("Tormenta", "cloud.bolt.rain.fill")
        }
    }

    static func buscar(_ nombre: String) async throws -> [Lugar] {
        struct R: Decodable {
            struct L: Decodable { var name: String; var admin1: String?; var country: String?; var latitude: Double; var longitude: Double }
            var results: [L]?
        }
        let r: R = try await pedir("https://geocoding-api.open-meteo.com/v1/search", ["name": nombre, "count": "6", "language": "es"])
        return (r.results ?? []).map {
            Lugar(nombre: $0.name, detalle: [$0.admin1, $0.country].compactMap { $0 }.joined(separator: ", "), lat: $0.latitude, lon: $0.longitude)
        }
    }

    private static func pedir<T: Decodable>(_ base: String, _ q: [String: String]) async throws -> T {
        var u = URLComponents(string: base)!
        u.queryItems = q.map { URLQueryItem(name: $0.key, value: $0.value) }
        let (d, r) = try await URLSession.shared.data(from: u.url!)
        guard (r as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self, from: d)
    }
}

// MARK: - Tareas: los Recordatorios del iPhone, el iPad y el Mac; y el próximo evento del Calendario

struct Tarea: Identifiable, Equatable { let id: String; var titulo: String; var fecha: Date?; var hecha = false }
struct Evento: Equatable { var titulo: String; var inicio: Date }

@MainActor @Observable
final class Agenda {
    static let compartida = Agenda()
    private(set) var tareas: [Tarea] = []
    private(set) var proximo: Evento?
    private(set) var permiso: Bool?
    @ObservationIgnored private let almacen = EKEventStore()

    func iniciar() async {
        if Demo.activa {
            permiso = true
            tareas = ["Enviar la hoja de vida", "Comprar audífonos", "Llamar al banco", "Lavar ropa"].map { Tarea(id: $0, titulo: $0) }
            proximo = Evento(titulo: "Reunión de equipo", inicio: Calendar.current.startOfDay(for: .now).addingTimeInterval(33 * 3600))
            return
        }
        permiso = (try? await almacen.requestFullAccessToReminders()) ?? false
        _ = try? await almacen.requestFullAccessToEvents()
        await leer()
        for await _ in NotificationCenter.default.notifications(named: .EKEventStoreChanged).map({ _ in () }) { await leer() }
    }

    func leer() async {
        guard !Demo.activa else { return }
        if permiso == true {
            let p = almacen.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
            let lista: [Tarea] = await withCheckedContinuation { c in
                almacen.fetchReminders(matching: p) { r in
                    c.resume(returning: (r ?? []).map {
                        Tarea(id: $0.calendarItemIdentifier, titulo: $0.title ?? "", fecha: $0.dueDateComponents.flatMap { Calendar.current.date(from: $0) })
                    })
                }
            }
            // Primero lo que tiene fecha, de la más cercana a la más lejana.
            let orden = lista.sorted { ($0.fecha ?? .distantFuture, $0.titulo) < ($1.fecha ?? .distantFuture, $1.titulo) }
            withAnimation(.smooth) { tareas = orden }
        }
        if EKEventStore.authorizationStatus(for: .event) == .fullAccess {
            let q = almacen.predicateForEvents(withStart: .now, end: .now.addingTimeInterval(36 * 3600), calendars: nil)
            proximo = almacen.events(matching: q).first { !$0.isAllDay && $0.startDate > .now }.map { Evento(titulo: $0.title ?? "Evento", inicio: $0.startDate) }
        }
    }

    func agregar(_ titulo: String) {
        let t = titulo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, permiso == true, let lista = almacen.defaultCalendarForNewReminders() else { return }
        let r = EKReminder(eventStore: almacen)
        r.title = t; r.calendar = lista
        try? almacen.save(r, commit: true)
        Task { await leer() }
    }

    func completar(_ t: Tarea) {
        guard let i = tareas.firstIndex(of: t), !t.hecha else { return }
        tareas[i].hecha = true
        Task {
            try? await Task.sleep(for: .seconds(0.7))
            if let r = almacen.calendarItem(withIdentifier: t.id) as? EKReminder {
                r.isCompleted = true
                try? almacen.save(r, commit: true)
            }
            withAnimation(.smooth) { tareas.removeAll { $0.id == t.id } }
        }
    }
}

// MARK: - Temporizador

@MainActor @Observable
final class Temporizador {
    static let compartido = Temporizador()
    private(set) var fin: Date?
    private(set) var total: TimeInterval = 0
    private(set) var sonando = false
    @ObservationIgnored private var espera: Task<Void, Never>?

    func empezar(_ minutos: Int) {
        parar()
        total = Double(minutos) * 60
        let f = Date.now.addingTimeInterval(total)
        fin = f
        Task {
            // Por si sales de la app: avisa igual con una notificación.
            let centro = UNUserNotificationCenter.current()
            guard !Demo.activa, (try? await centro.requestAuthorization(options: [.alert, .sound])) == true, fin == f else { return }
            let c = UNMutableNotificationContent()
            c.title = "Terminó el temporizador"; c.sound = .default
            try? await centro.add(UNNotificationRequest(identifier: "temporizador", content: c,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(f.timeIntervalSinceNow, 1), repeats: false)))
        }
        espera = Task {
            try? await Task.sleep(for: .seconds(total))
            guard !Task.isCancelled else { return }
            withAnimation { sonando = true; fin = nil }
            for _ in 0..<40 where !Task.isCancelled {
                AudioServicesPlayAlertSound(1005)
                try? await Task.sleep(for: .seconds(1.6))
            }
            if !Task.isCancelled { withAnimation { sonando = false } }
        }
    }

    func parar() {
        espera?.cancel(); espera = nil
        fin = nil; sonando = false
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["temporizador"])
    }
}
