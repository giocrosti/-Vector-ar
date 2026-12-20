import SwiftUI
import VectorARCore

struct EquipmentScreen: View {
    @ObservedObject private var preferences = GamePreferences.shared
    var body: some View {
        List {
            ForEach(WeaponKind.allCases, id: \.self) { weapon in
                Button { preferences.selectedWeapon = weapon } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(weapon.label).font(.headline)
                            Text(description(weapon)).font(.caption).foregroundStyle(.cyan)
                            Text("Danno \(Int(TuningStore.shared.tuning.weapon(weapon).damage)) · Caricatore \(TuningStore.shared.tuning.weapon(weapon).magazineCapacity) · Portata \(weapon.configuration.range, specifier: "%.1f") m")
                                .font(.caption).foregroundStyle(.secondary)
                            Text("Cadenza \(weapon.configuration.shotsPerSecond, specifier: "%.1f")/s · Ricarica \(weapon.configuration.reloadDuration, specifier: "%.1f") s")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if preferences.selectedWeapon == weapon { Image(systemName: "checkmark.circle.fill").foregroundStyle(.cyan) }
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }.navigationTitle("Equipaggiamento")
    }

    private func description(_ weapon: WeaponKind) -> String {
        switch weapon {
        case .pulse: "Impulso preciso a tiro singolo"
        case .flux: "Fuoco automatico a pressione continua"
        case .nova: "Impulso ad alta energia con carica"
        case .arc: "Scarica a corto raggio"
        }
    }
}
