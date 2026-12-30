import AppIntents

// Para Siri y la app Atajos. También es la puerta para que otro asistente controle las luces.

enum EscenaAtajo: String, AppEnum {
    case concentracion = "Concentración", relajarme = "Relajarme", pelicula = "Película", dormir = "Dormir"
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Escena"
    static let caseDisplayRepresentations: [EscenaAtajo: DisplayRepresentation] = [
        .concentracion: "Concentración", .relajarme: "Relajarme", .pelicula: "Película", .dormir: "Dormir"]
}

struct PonerEscena: AppIntent {
    static let title: LocalizedStringResource = "Poner escena de luces"
    static let openAppWhenRun = true
    @Parameter(title: "Escena") var escena: EscenaAtajo
    @MainActor func perform() async throws -> some IntentResult {
        Luces.compartida.iniciar()
        if let e = Escena.todas.first(where: { $0.id == escena.rawValue }) { Luces.compartida.aplicar(e) }
        return .result()
    }
}

struct EncenderLuces: AppIntent {
    static let title: LocalizedStringResource = "Encender las luces"
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        Luces.compartida.iniciar(); Luces.compartida.encender(true)
        return .result()
    }
}

struct ApagarLuces: AppIntent {
    static let title: LocalizedStringResource = "Apagar las luces"
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        Luces.compartida.iniciar(); Luces.compartida.encender(false)
        return .result()
    }
}

struct AtajosDeAmbient: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PonerEscena(), phrases: ["Pon \(\.$escena) en \(.applicationName)", "Modo \(\.$escena) en \(.applicationName)"],
                    shortTitle: "Poner escena", systemImageName: "lightbulb.max.fill")
        AppShortcut(intent: EncenderLuces(), phrases: ["Enciende las luces de \(.applicationName)"], shortTitle: "Encender luces", systemImageName: "lightbulb.fill")
        AppShortcut(intent: ApagarLuces(), phrases: ["Apaga las luces de \(.applicationName)"], shortTitle: "Apagar luces", systemImageName: "lightbulb.slash.fill")
    }
}
