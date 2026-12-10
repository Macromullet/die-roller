import Foundation
import Observation

enum DiceMaterial: String, CaseIterable, Codable {
    case ivory, steel, rubber, wood, gummy

    var title: LocalizedStringResource {
        switch self {
        case .gummy: "Gummy"
        case .ivory: "Ivory"
        case .steel: "Steel"
        case .rubber: "Rubber"
        case .wood: "Wood"
        }
    }

    var detail: LocalizedStringResource {
        switch self {
        case .gummy: "Translucent candy with a glossy shell and playful bounce."
        case .ivory: "Warm satin finish. Balanced weight and bounce."
        case .steel: "Cool reflections. Heavy and resistant to a finger push."
        case .rubber: "Matte texture. Light, grippy, and springy."
        case .wood: "Natural grain. Light with a gentle bounce."
        }
    }

    // Relative, play-tuned masses in the scene's enlarged coordinate system.
    // Gravity stays identical for every material.
    var mass: Float {
        switch self {
        case .gummy: 0.022
        case .ivory: 0.03
        case .steel: 0.09
        case .rubber: 0.02
        case .wood: 0.014
        }
    }

    var friction: Float {
        switch self {
        case .gummy: 0.85
        case .ivory: 0.8
        case .steel: 0.48
        case .rubber: 0.95
        case .wood: 0.65
        }
    }

    var restitution: Float {
        switch self {
        case .gummy: 0.75
        case .ivory: 0.46
        case .steel: 0.32
        case .rubber: 0.68
        case .wood: 0.38
        }
    }
}

enum TableSurface: String, CaseIterable, Codable {
    case felt, wood, glass, steel

    var title: LocalizedStringResource {
        switch self {
        case .felt: "Felt"
        case .wood: "Wood"
        case .glass: "Smoked glass"
        case .steel: "Steel"
        }
    }

    var detail: LocalizedStringResource {
        switch self {
        case .felt: "Soft fibers cushion landings and help dice settle."
        case .wood: "Lacquered grain with a firmer landing."
        case .glass: "Glossy smoked glass with a smooth, lively roll."
        case .steel: "Brushed metal with crisp reflections and firm rebounds."
        }
    }

    var friction: Float {
        switch self {
        case .felt: 0.9
        case .wood: 0.65
        case .glass: 0.38
        case .steel: 0.48
        }
    }

    var restitution: Float {
        switch self {
        case .felt: 0.29
        case .wood: 0.4
        case .glass: 0.48
        case .steel: 0.44
        }
    }
}

enum TrayLighting: String, CaseIterable, Codable {
    case studio, goldenHour, moonlight, dramatic

    var title: LocalizedStringResource {
        switch self {
        case .studio: "Studio"
        case .goldenHour: "Golden hour"
        case .moonlight: "Moonlight"
        case .dramatic: "Spotlight"
        }
    }
}

enum TrayTheme: String, CaseIterable, Codable {
    case classic, cloudCastle, candyShop

    var title: LocalizedStringResource {
        switch self {
        case .classic: "Classic"
        case .cloudCastle: "Cloud Castle"
        case .candyShop: "Candy Shop"
        }
    }
}

/// A small value snapshot, independent of the renderer and persistence.
struct TrayPreferences: Equatable {
    var theme: TrayTheme = .classic
    var diceMaterial: DiceMaterial = .ivory
    var tableSurface: TableSurface = .felt
    var lighting: TrayLighting = .studio
    var gravity = 1.0

    var isZeroGravity: Bool { Self.validGravity(gravity) == 0 }

    var isBlackHole: Bool { gravity >= 7.95 }

    // Piecewise mapping puts Earth at the center despite unequal gravity ranges.
    var gravitySliderPosition: Double {
        get { gravity <= 1 ? gravity : 1 + (gravity - 1) / 7 }
        set { gravity = newValue <= 1 ? newValue : 1 + (newValue - 1) * 7 }
    }

    var gravityAcceleration: Float { Float(Self.validGravity(gravity)) * 9.81 }

    static func validGravity(_ value: Double) -> Double {
        value.isFinite ? min(8, max(0, value)) : 1
    }
    var hapticsEnabled = true
}

/// One app-owned store; unknown saved options fall back independently.
@MainActor @Observable
final class PreferenceStore {
    @ObservationIgnored private let defaults: UserDefaults
    var value: TrayPreferences {
        didSet {
            defaults.set(value.theme.rawValue, forKey: "tray.theme")
            defaults.set(value.diceMaterial.rawValue, forKey: "tray.diceMaterial")
            defaults.set(value.tableSurface.rawValue, forKey: "tray.tableSurface")
            defaults.set(value.lighting.rawValue, forKey: "tray.lighting")
            defaults.set(TrayPreferences.validGravity(value.gravity), forKey: "tray.gravity")
            defaults.set(value.hapticsEnabled, forKey: "tray.hapticsEnabled")
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        value = TrayPreferences(
            theme: TrayTheme(rawValue: defaults.string(forKey: "tray.theme") ?? "") ?? .classic,
            diceMaterial: DiceMaterial(rawValue: defaults.string(forKey: "tray.diceMaterial") ?? "") ?? .ivory,
            tableSurface: TableSurface(rawValue: defaults.string(forKey: "tray.tableSurface") ?? "") ?? .felt,
            lighting: TrayLighting(rawValue: defaults.string(forKey: "tray.lighting") ?? "") ?? .studio,
            gravity: TrayPreferences.validGravity(defaults.object(forKey: "tray.gravity") as? Double ?? 1),
            hapticsEnabled: defaults.object(forKey: "tray.hapticsEnabled") as? Bool ?? true)
    }
}
