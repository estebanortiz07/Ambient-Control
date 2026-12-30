import CoreText
import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xff) / 255, green: Double(hex >> 8 & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
}

extension View {
    /// Pieza de Liquid Glass. Un poco oscurecida, para que el texto blanco siempre se lea.
    func cristal(_ radio: CGFloat = 36, tinte: Color = .black.opacity(0.16)) -> some View {
        glassEffect(.clear.tint(tinte), in: .rect(cornerRadius: radio, style: .continuous))
    }
    func llenar(_ a: Alignment = .center) -> some View { frame(maxWidth: .infinity, maxHeight: .infinity, alignment: a) }
}

/// Botón redondo de cristal.
struct BotonCristal: View {
    let icono: String, nombre: String
    var tam: CGFloat = 56
    var activo = false
    let accion: () -> Void
    var body: some View {
        Button(action: accion) {
            Image(systemName: icono).font(.system(size: tam * 0.4, weight: .semibold))
                .foregroundStyle(activo ? .black : .white)
                .frame(width: tam, height: tam)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .glassEffect(activo ? .regular.tint(.white).interactive() : .clear.interactive(), in: .circle)
        .accessibilityLabel(nombre)
        .accessibilityAddTraits(activo ? .isSelected : [])
    }
}

/// Barra gruesa que se arrastra, como las del Centro de control.
struct Barra: View {
    let valor: Double, nombre: String
    var icono: String?
    var color = Color.white
    let cambio: (Double) -> Void
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Rectangle().fill(.white.opacity(0.14))
                Rectangle().fill(color.opacity(0.92)).frame(width: g.size.width * min(max(valor, 0), 1))
                if let icono {
                    Image(systemName: icono).font(.system(size: g.size.height * 0.38, weight: .semibold))
                        .foregroundStyle(valor > 0.12 ? Color.black.opacity(0.65) : .white)
                        .padding(.leading, g.size.height * 0.36)
                }
            }
            .clipShape(.capsule)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { cambio(min(max($0.location.x / g.size.width, 0), 1)) })
        }
        .accessibilityElement()
        .accessibilityLabel(nombre)
        .accessibilityValue(Text(valor, format: .percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { cambio(min(max(valor + ($0 == .increment ? 0.1 : -0.1), 0), 1)) }
    }
}

/// Texto convertido en forma, para poder hacerlo de cristal.
struct FormaDeTexto: Shape {
    let texto: String
    func path(in r: CGRect) -> Path {
        let base = UIFont.systemFont(ofSize: 300, weight: .bold)
        let fuente = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 300) } ?? base
        let linea = CTLineCreateWithAttributedString(NSAttributedString(string: texto, attributes: [.font: fuente, .kern: -6]))
        let trazo = CGMutablePath()
        for run in CTLineGetGlyphRuns(linea) as! [CTRun] {
            let n = CTRunGetGlyphCount(run)
            var glifos = [CGGlyph](repeating: 0, count: n), puntos = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &glifos); CTRunGetPositions(run, CFRange(), &puntos)
            for i in 0..<n {
                if let p = CTFontCreatePathForGlyph(fuente, glifos[i], nil) {
                    trazo.addPath(p, transform: CGAffineTransform(translationX: puntos[i].x, y: puntos[i].y))
                }
            }
        }
        let caja = trazo.boundingBoxOfPath
        guard caja.width > 0, caja.height > 0 else { return Path() }
        let k = min(r.width / caja.width, r.height / caja.height)
        return Path(trazo).applying(CGAffineTransform(translationX: -caja.midX, y: -caja.midY)
            .concatenating(CGAffineTransform(scaleX: k, y: -k))
            .concatenating(CGAffineTransform(translationX: r.midX, y: r.midY)))
    }
}

/// Seda iluminada por tus luces: el fondo toma su color. Con las luces apagadas, azul de noche.
struct Fondo: View {
    let color: UInt32?, brillo: Double

    private func tono(_ dh: Double, _ s: Double, _ b: Double) -> Color {
        var h: CGFloat = 0.64, sat: CGFloat = 0.72, l: CGFloat = 0, a: CGFloat = 0
        if let color { UIColor(Color(hex: color)).getHue(&h, saturation: &sat, brightness: &l, alpha: &a) }
        // La luz blanca se ve como un gris azulado, no como un fondo blanco donde no se lee nada.
        if sat < 0.12 { h = 0.6; sat = 0.16 }
        let fuerza = (color == nil ? 0.8 : 0.72 + 0.28 * brillo) * (sat < 0.2 ? 0.66 : 1)
        return Color(hue: (Double(h) + dh + 1).truncatingRemainder(dividingBy: 1), saturation: min(Double(sat) * s, 1), brightness: b * fuerza)
    }

    var body: some View {
        ZStack {
            MeshGradient(width: 3, height: 3,
                points: [[0, 0], [0.45, 0], [1, 0], [0, 0.55], [0.58, 0.42], [1, 0.6], [0, 1], [0.5, 1], [1, 1]],
                colors: [tono(-0.015, 0.95, 0.46), tono(0, 0.9, 0.64), tono(-0.01, 1, 0.34),
                         tono(0.008, 0.9, 0.72), tono(0, 0.75, 0.88), tono(-0.025, 1, 0.5),
                         tono(-0.02, 1, 0.26), tono(0, 0.95, 0.52), tono(-0.035, 1, 0.2)])
            Canvas { c, t in
                pliegue(&c, t, [0.62, 0.30, 0.98, 0.18], luz: 0.30)
                pliegue(&c, t, [0.95, 0.72, 0.52, 0.40], luz: 0.22)
                pliegue(&c, t, [1.15, 0.86, 1.05, 0.70], luz: 0.26)
            }
            .blendMode(.softLight)
        }
        .animation(.smooth(duration: 0.9), value: color)
        .animation(.smooth(duration: 0.4), value: brillo)
        .ignoresSafeArea()
    }

    /// Un doblez de la tela: borde de luz nítido arriba que se pierde hacia abajo.
    private func pliegue(_ c: inout GraphicsContext, _ t: CGSize, _ y: [Double], luz: Double) {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: y[0] * t.height))
        p.addCurve(to: CGPoint(x: t.width, y: y[3] * t.height),
                   control1: CGPoint(x: t.width * 0.35, y: y[1] * t.height), control2: CGPoint(x: t.width * 0.6, y: y[2] * t.height))
        p.addLine(to: CGPoint(x: t.width, y: t.height)); p.addLine(to: CGPoint(x: 0, y: t.height)); p.closeSubpath()
        c.fill(p, with: .linearGradient(Gradient(colors: [.white.opacity(luz * 3), .black.opacity(0.35)]),
                                        startPoint: CGPoint(x: t.width * 0.45, y: (y.min() ?? 0) * t.height),
                                        endPoint: CGPoint(x: t.width * 0.62, y: ((y.min() ?? 0) + 0.7) * t.height)))
    }
}

struct Dock: View {
    @Bindable private var nav = Navegacion.compartida
    @Environment(\.openURL) private var abrir

    var body: some View {
        HStack(spacing: 14) {
            icono("Inicio", "square.grid.2x2.fill", [0x5AC8FA, 0x0A6CFF], .inicio)
            icono("Música", "music.note", [0xFF6482, 0xFA233B], .musica)
            icono("Luces", "lightbulb.fill", [0xFFD84D, 0xFF9F0A], .luces)
            icono("Tareas", "checklist", [0x8E8E93, 0x3A3A3C], .tareas)
            icono("Temporizador", "timer", [0xFFB340, 0xFF6B00], .tiempo)
            Capsule().fill(.white.opacity(0.25)).frame(width: 1.5, height: 44)
            boton("Duet", "sparkles", [0xE8A07C, 0xC2603A]) { abrir(URL(string: "https://claude.ai/duet")!) }
            boton("Reposo", "clock.fill", [0x4B5B8C, 0x1B2340]) { nav.descansar() }
            boton("Ajustes", "gearshape.fill", [0xAEAEB2, 0x636366]) { nav.ajustes = true }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .cristal(30)
    }

    private func icono(_ n: String, _ s: String, _ c: [UInt32], _ p: Pagina) -> some View {
        boton(n, s, c, activo: nav.pagina == p) { withAnimation(.snappy(duration: 0.35)) { nav.pagina = p } }
    }

    private func boton(_ n: String, _ s: String, _ c: [UInt32], activo: Bool = false, _ accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            Image(systemName: s).font(.system(size: 27, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .background(LinearGradient(colors: c.map(Color.init(hex:)), startPoint: .top, endPoint: .bottom), in: .rect(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                .overlay(alignment: .bottom) { if activo { Circle().fill(.white).frame(width: 5, height: 5).offset(y: 9) } }
        }
        .buttonStyle(Encoger())
        .accessibilityLabel(n)
        .accessibilityAddTraits(activo ? .isSelected : [])
    }
}

struct Encoger: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.scaleEffect(c.isPressed ? 0.9 : 1).animation(.snappy(duration: 0.2), value: c.isPressed)
    }
}
