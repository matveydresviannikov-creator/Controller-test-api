import SwiftUI
import UIKit
import CoreHaptics

@main
struct VibroTestApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

// API для управления вибрацией
@MainActor
final class Haptics: ObservableObject {
    @Published var status = "Готово"
    private var engine: CHHapticEngine?
    private var player: CHHapticPatternPlayer?
    let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    /// Непрерывная вибрация (до 30 секунд)
    func vibrate(intensity: Double, sharpness: Double, duration: Double) {
        play([event(.hapticContinuous, intensity, sharpness, at: 0, duration: duration)])
    }

    /// Серия коротких ударов
    func pulses(count: Int, interval: Double, intensity: Double, sharpness: Double) {
        play((0..<count).map {
            event(.hapticTransient, intensity, sharpness, at: Double($0) * interval)
        })
    }

    func stop() {
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
        status = "Остановлено"
    }

    private func event(_ type: CHHapticEvent.EventType, _ intensity: Double,
                       _ sharpness: Double, at time: Double,
                       duration: Double = 0) -> CHHapticEvent {
        CHHapticEvent(eventType: type, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(intensity)),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(sharpness))
        ], relativeTime: time, duration: duration)
    }

    private func play(_ events: [CHHapticEvent]) {
        guard supported else { status = "Устройство не поддерживает Core Haptics"; return }
        do {
            try? player?.stop(atTime: CHHapticTimeImmediate)
            if engine == nil { engine = try CHHapticEngine() }
            try engine?.start()
            let pattern = try CHHapticPattern(events: events, parameters: [])
            player = try engine?.makePlayer(with: pattern)
            try player?.start(atTime: CHHapticTimeImmediate)
            status = "Вибрация запущена"
        } catch {
            engine = nil // при следующем нажатии создадим заново
            status = "Ошибка: \(error.localizedDescription)"
        }
    }
}

struct ContentView: View {
    @StateObject private var haptics = Haptics()
    @State private var intensity = 1.0
    @State private var sharpness = 0.5
    @State private var duration = 2.0

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Параметры")) {
                    slider("Сила", $intensity, 0...1)
                    slider("Резкость", $sharpness, 0...1)
                    slider("Длительность, с", $duration, 0.1...10)
                }
                Section(header: Text("Тест мотора")) {
                    Button("Запустить вибрацию") {
                        haptics.vibrate(intensity: intensity, sharpness: sharpness, duration: duration)
                    }
                    Button("10 импульсов") {
                        haptics.pulses(count: 10, interval: 0.15,
                                       intensity: intensity, sharpness: sharpness)
                    }
                    Button("Стоп", role: .destructive) { haptics.stop() }
                }
                Section(header: Text("Системные эффекты")) {
                    Button("Лёгкий удар") { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                    Button("Сильный удар") { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
                    Button("Успех") { UINotificationFeedbackGenerator().notificationOccurred(.success) }
                    Button("Ошибка") { UINotificationFeedbackGenerator().notificationOccurred(.error) }
                }
                Section(header: Text("Статус")) { Text(haptics.status) }
            }
            .navigationTitle("Тест вибрации")
        }
    }

    private func slider(_ title: String, _ value: Binding<Double>,
                        _ range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading) {
            Text("\(title): \(value.wrappedValue, specifier: "%.2f")")
            Slider(value: value, in: range)
        }
    }
}
