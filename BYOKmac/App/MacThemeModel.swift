import AppKit
import Foundation
import MacAppFoundation
import SwiftUI

extension MacAppThemeID {
  static let espresso: Self = "espresso"
  static let stone: Self = "stone"
}

@MainActor
enum MacThemes {
  /// App-owned macOS theme catalog starting from `MacAppFoundation`'s theme family
  /// and extended with BYOK Chat Pro presets (`espresso`, `stone`).
  ///
  /// Keeps every `MacAppThemeID` stable so persisted selections, Pro gating,
  /// and `ThemePickerView` continue to work seamlessly, while giving BYOK Chat
  /// full control over every palette token (especially `codeSurface`,
  /// `separator`, `selection`, `textMuted`, and `accentForeground`).
  static let all: [MacAppTheme] = [
    system,
    githubDarkDimmed,
    midnight,
    ocean,
    aurora,
    ember,
    espresso,
    graphite,
    porcelain,
    blossom,
    morningMist,
    softSage,
    sunrise,
    stone,
    githubLight,
  ]

  static func theme(for id: MacAppThemeID) -> MacAppTheme? {
    all.first { $0.id == id }
  }

  static let system = MacAppTheme(
    id: .system,
    name: "System",
    caption: "Follow macOS appearance",
    preferredColorScheme: nil,
    palette: MacAppThemePalette(
      canvas: Color(nsColor: .windowBackgroundColor),
      canvasTop: Color(nsColor: .windowBackgroundColor),
      surface: Color(nsColor: .controlBackgroundColor),
      surfaceRaised: Color(nsColor: .underPageBackgroundColor),
      border: Color(nsColor: .separatorColor),
      separator: Color(nsColor: .separatorColor),
      selection: Color.accentColor.opacity(0.12),
      codeSurface: Color(nsColor: .textBackgroundColor),
      textPrimary: Color(nsColor: .labelColor),
      textSecondary: Color(nsColor: .secondaryLabelColor),
      textMuted: Color(nsColor: .tertiaryLabelColor),
      accent: .accentColor,
      accentSoft: Color.accentColor.opacity(0.10),
      accentForeground: Color(nsColor: .alternateSelectedControlTextColor),
      success: Color(nsColor: .systemGreen),
      warning: Color(nsColor: .systemOrange),
      destructive: Color(nsColor: .systemRed),
      shadow: .black.opacity(0.18)
    )
  )

  // MARK: - Dark Themes

  static let githubDarkDimmed = preset(
    id: .githubDarkDimmed,
    name: "GitHub Dark Dimmed",
    caption: "Soft developer dark",
    colorScheme: .dark,
    canvas: Color(red: 0.133, green: 0.153, blue: 0.180),
    canvasTop: Color(red: 0.110, green: 0.129, blue: 0.157),
    surface: Color(red: 0.176, green: 0.200, blue: 0.231),
    surfaceRaised: Color(red: 0.220, green: 0.247, blue: 0.282),
    border: Color(red: 0.290, green: 0.325, blue: 0.369).opacity(0.85),
    separator: Color(red: 0.255, green: 0.286, blue: 0.329).opacity(0.75),
    selection: Color(red: 0.325, green: 0.608, blue: 0.961).opacity(0.17),
    codeSurface: Color(red: 0.110, green: 0.129, blue: 0.157),
    textPrimary: Color(red: 0.804, green: 0.847, blue: 0.890),
    textSecondary: Color(red: 0.565, green: 0.616, blue: 0.671),
    textMuted: Color(red: 0.443, green: 0.494, blue: 0.549),
    accent: Color(red: 0.290, green: 0.569, blue: 0.945),
    accentSoft: Color(red: 0.290, green: 0.569, blue: 0.945).opacity(0.16),
    accentForeground: .white,
    success: Color(red: 0.341, green: 0.671, blue: 0.353),
    warning: Color(red: 0.843, green: 0.620, blue: 0.184),
    destructive: Color(red: 0.898, green: 0.325, blue: 0.294),
    shadow: Color.black.opacity(0.22)
  )

  static let midnight = preset(
    id: .midnight,
    name: "Midnight",
    caption: "Ink & violet",
    colorScheme: .dark,
    canvas: Color(red: 0.055, green: 0.050, blue: 0.090),
    canvasTop: Color(red: 0.095, green: 0.072, blue: 0.155),
    surface: Color(red: 0.105, green: 0.095, blue: 0.152),
    surfaceRaised: Color(red: 0.145, green: 0.130, blue: 0.204),
    border: Color(red: 0.720, green: 0.650, blue: 0.950).opacity(0.14),
    separator: Color(red: 0.720, green: 0.650, blue: 0.950).opacity(0.10),
    selection: Color(red: 0.565, green: 0.388, blue: 0.965).opacity(0.18),
    codeSurface: Color(red: 0.078, green: 0.070, blue: 0.120),
    textPrimary: Color(red: 0.965, green: 0.955, blue: 0.985),
    textSecondary: Color(red: 0.695, green: 0.675, blue: 0.770),
    textMuted: Color(red: 0.525, green: 0.505, blue: 0.600),
    accent: Color(red: 0.565, green: 0.388, blue: 0.965),
    accentSoft: Color(red: 0.565, green: 0.388, blue: 0.965).opacity(0.16),
    accentForeground: .white,
    success: Color(red: 0.315, green: 0.855, blue: 0.635),
    warning: Color(red: 1.000, green: 0.710, blue: 0.300),
    destructive: Color(red: 1.000, green: 0.390, blue: 0.475),
    shadow: Color.black.opacity(0.28)
  )

  static let ocean = preset(
    id: .ocean,
    name: "Ocean",
    caption: "Deep blue",
    colorScheme: .dark,
    canvas: Color(red: 0.025, green: 0.075, blue: 0.115),
    canvasTop: Color(red: 0.035, green: 0.135, blue: 0.195),
    surface: Color(red: 0.052, green: 0.125, blue: 0.175),
    surfaceRaised: Color(red: 0.078, green: 0.172, blue: 0.228),
    border: Color(red: 0.350, green: 0.800, blue: 0.920).opacity(0.17),
    separator: Color(red: 0.350, green: 0.800, blue: 0.920).opacity(0.12),
    selection: Color(red: 0.165, green: 0.710, blue: 0.930).opacity(0.17),
    codeSurface: Color(red: 0.035, green: 0.098, blue: 0.142),
    textPrimary: Color(red: 0.925, green: 0.980, blue: 1.000),
    textSecondary: Color(red: 0.585, green: 0.745, blue: 0.810),
    textMuted: Color(red: 0.435, green: 0.585, blue: 0.655),
    accent: Color(red: 0.165, green: 0.710, blue: 0.930),
    accentSoft: Color(red: 0.165, green: 0.710, blue: 0.930).opacity(0.16),
    accentForeground: Color(red: 0.016, green: 0.078, blue: 0.122),
    success: Color(red: 0.250, green: 0.865, blue: 0.650),
    warning: Color(red: 1.000, green: 0.710, blue: 0.300),
    destructive: Color(red: 1.000, green: 0.410, blue: 0.440),
    shadow: Color.black.opacity(0.25)
  )

  static let aurora = preset(
    id: .aurora,
    name: "Aurora",
    caption: "Forest glow",
    colorScheme: .dark,
    canvas: Color(red: 0.035, green: 0.085, blue: 0.075),
    canvasTop: Color(red: 0.060, green: 0.140, blue: 0.118),
    surface: Color(red: 0.072, green: 0.135, blue: 0.118),
    surfaceRaised: Color(red: 0.102, green: 0.180, blue: 0.155),
    border: Color(red: 0.450, green: 0.920, blue: 0.710).opacity(0.15),
    separator: Color(red: 0.450, green: 0.920, blue: 0.710).opacity(0.10),
    selection: Color(red: 0.290, green: 0.855, blue: 0.625).opacity(0.16),
    codeSurface: Color(red: 0.050, green: 0.108, blue: 0.094),
    textPrimary: Color(red: 0.935, green: 0.985, blue: 0.962),
    textSecondary: Color(red: 0.610, green: 0.765, blue: 0.695),
    textMuted: Color(red: 0.455, green: 0.600, blue: 0.535),
    accent: Color(red: 0.290, green: 0.855, blue: 0.625),
    accentSoft: Color(red: 0.290, green: 0.855, blue: 0.625).opacity(0.15),
    accentForeground: Color(red: 0.024, green: 0.102, blue: 0.078),
    success: Color(red: 0.335, green: 0.890, blue: 0.655),
    warning: Color(red: 1.000, green: 0.735, blue: 0.300),
    destructive: Color(red: 1.000, green: 0.430, blue: 0.450),
    shadow: Color.black.opacity(0.25)
  )

  static let ember = preset(
    id: .ember,
    name: "Ember",
    caption: "Cinder & coral",
    colorScheme: .dark,
    canvas: Color(red: 0.100, green: 0.045, blue: 0.045),
    canvasTop: Color(red: 0.165, green: 0.068, blue: 0.062),
    surface: Color(red: 0.155, green: 0.074, blue: 0.072),
    surfaceRaised: Color(red: 0.215, green: 0.102, blue: 0.096),
    border: Color(red: 1.000, green: 0.520, blue: 0.390).opacity(0.17),
    separator: Color(red: 1.000, green: 0.520, blue: 0.390).opacity(0.11),
    selection: Color(red: 0.945, green: 0.365, blue: 0.245).opacity(0.18),
    codeSurface: Color(red: 0.125, green: 0.056, blue: 0.056),
    textPrimary: Color(red: 1.000, green: 0.955, blue: 0.925),
    textSecondary: Color(red: 0.810, green: 0.650, blue: 0.595),
    textMuted: Color(red: 0.635, green: 0.485, blue: 0.435),
    accent: Color(red: 0.945, green: 0.365, blue: 0.245),
    accentSoft: Color(red: 0.945, green: 0.365, blue: 0.245).opacity(0.16),
    accentForeground: .white,
    success: Color(red: 0.370, green: 0.870, blue: 0.610),
    warning: Color(red: 1.000, green: 0.710, blue: 0.260),
    destructive: Color(red: 1.000, green: 0.320, blue: 0.390),
    shadow: Color.black.opacity(0.28)
  )

  static let espresso = preset(
    id: .espresso,
    name: "Espresso",
    caption: "Roast & amber",
    colorScheme: .dark,
    canvas: Color(red: 0.082, green: 0.067, blue: 0.055),
    canvasTop: Color(red: 0.122, green: 0.094, blue: 0.071),
    surface: Color(red: 0.129, green: 0.106, blue: 0.082),
    surfaceRaised: Color(red: 0.180, green: 0.145, blue: 0.114),
    border: Color(red: 0.940, green: 0.750, blue: 0.480).opacity(0.16),
    separator: Color(red: 0.940, green: 0.750, blue: 0.480).opacity(0.10),
    selection: Color(red: 0.910, green: 0.639, blue: 0.239).opacity(0.18),
    codeSurface: Color(red: 0.102, green: 0.082, blue: 0.063),
    textPrimary: Color(red: 0.969, green: 0.945, blue: 0.910),
    textSecondary: Color(red: 0.761, green: 0.690, blue: 0.612),
    textMuted: Color(red: 0.569, green: 0.494, blue: 0.420),
    accent: Color(red: 0.910, green: 0.639, blue: 0.239),
    accentSoft: Color(red: 0.910, green: 0.639, blue: 0.239).opacity(0.16),
    accentForeground: Color(red: 0.082, green: 0.067, blue: 0.055),
    success: Color(red: 0.310, green: 0.820, blue: 0.545),
    warning: Color(red: 0.961, green: 0.718, blue: 0.259),
    destructive: Color(red: 0.949, green: 0.388, blue: 0.388),
    shadow: Color.black.opacity(0.28)
  )

  static let graphite = preset(
    id: .graphite,
    name: "Graphite",
    caption: "Quiet monochrome",
    colorScheme: .dark,
    canvas: Color(red: 0.062, green: 0.067, blue: 0.078),
    canvasTop: Color(red: 0.100, green: 0.106, blue: 0.120),
    surface: Color(red: 0.110, green: 0.116, blue: 0.132),
    surfaceRaised: Color(red: 0.162, green: 0.172, blue: 0.194),
    border: Color.white.opacity(0.12),
    separator: Color.white.opacity(0.08),
    selection: Color(red: 0.765, green: 0.800, blue: 0.855).opacity(0.15),
    codeSurface: Color(red: 0.084, green: 0.090, blue: 0.104),
    textPrimary: Color(red: 0.965, green: 0.970, blue: 0.980),
    textSecondary: Color(red: 0.675, green: 0.695, blue: 0.735),
    textMuted: Color(red: 0.515, green: 0.535, blue: 0.575),
    accent: Color(red: 0.765, green: 0.800, blue: 0.855),
    accentSoft: Color(red: 0.765, green: 0.800, blue: 0.855).opacity(0.14),
    accentForeground: Color(red: 0.062, green: 0.067, blue: 0.078),
    success: Color(red: 0.350, green: 0.840, blue: 0.610),
    warning: Color(red: 0.980, green: 0.700, blue: 0.280),
    destructive: Color(red: 1.000, green: 0.390, blue: 0.450),
    shadow: Color.black.opacity(0.30)
  )

  // MARK: - Light Themes

  static let porcelain = preset(
    id: .porcelain,
    name: "Porcelain",
    caption: "Warm light",
    colorScheme: .light,
    canvas: Color(red: 0.955, green: 0.945, blue: 0.920),
    canvasTop: Color(red: 0.985, green: 0.975, blue: 0.950),
    surface: Color(red: 1.000, green: 0.995, blue: 0.980),
    surfaceRaised: Color(red: 0.928, green: 0.912, blue: 0.878),
    border: Color(red: 0.180, green: 0.150, blue: 0.120).opacity(0.13),
    separator: Color(red: 0.180, green: 0.150, blue: 0.120).opacity(0.09),
    selection: Color(red: 0.385, green: 0.285, blue: 0.850).opacity(0.11),
    codeSurface: Color(red: 0.935, green: 0.922, blue: 0.892),
    textPrimary: Color(red: 0.130, green: 0.115, blue: 0.105),
    textSecondary: Color(red: 0.390, green: 0.365, blue: 0.330),
    textMuted: Color(red: 0.515, green: 0.485, blue: 0.445),
    accent: Color(red: 0.385, green: 0.285, blue: 0.850),
    accentSoft: Color(red: 0.385, green: 0.285, blue: 0.850).opacity(0.10),
    accentForeground: .white,
    success: Color(red: 0.080, green: 0.590, blue: 0.385),
    warning: Color(red: 0.850, green: 0.490, blue: 0.070),
    destructive: Color(red: 0.850, green: 0.180, blue: 0.260),
    shadow: Color.black.opacity(0.10)
  )

  static let blossom = preset(
    id: .blossom,
    name: "Blossom",
    caption: "Rose & plum",
    colorScheme: .light,
    canvas: Color(red: 0.970, green: 0.928, blue: 0.942),
    canvasTop: Color(red: 1.000, green: 0.970, blue: 0.976),
    surface: Color(red: 1.000, green: 0.985, blue: 0.990),
    surfaceRaised: Color(red: 0.938, green: 0.870, blue: 0.900),
    border: Color(red: 0.390, green: 0.180, blue: 0.280).opacity(0.14),
    separator: Color(red: 0.390, green: 0.180, blue: 0.280).opacity(0.09),
    selection: Color(red: 0.735, green: 0.220, blue: 0.440).opacity(0.11),
    codeSurface: Color(red: 0.948, green: 0.896, blue: 0.916),
    textPrimary: Color(red: 0.225, green: 0.100, blue: 0.165),
    textSecondary: Color(red: 0.475, green: 0.320, blue: 0.385),
    textMuted: Color(red: 0.590, green: 0.440, blue: 0.500),
    accent: Color(red: 0.735, green: 0.220, blue: 0.440),
    accentSoft: Color(red: 0.735, green: 0.220, blue: 0.440).opacity(0.10),
    accentForeground: .white,
    success: Color(red: 0.090, green: 0.585, blue: 0.385),
    warning: Color(red: 0.860, green: 0.500, blue: 0.080),
    destructive: Color(red: 0.830, green: 0.165, blue: 0.300),
    shadow: Color(red: 0.300, green: 0.100, blue: 0.190).opacity(0.10)
  )

  static let morningMist = preset(
    id: .morningMist,
    name: "Morning Mist",
    caption: "Sky & lavender",
    colorScheme: .light,
    canvas: Color(red: 0.925, green: 0.950, blue: 0.985),
    canvasTop: Color(red: 0.975, green: 0.982, blue: 1.000),
    surface: Color(red: 0.985, green: 0.990, blue: 1.000),
    surfaceRaised: Color(red: 0.865, green: 0.900, blue: 0.960),
    border: Color(red: 0.160, green: 0.290, blue: 0.520).opacity(0.14),
    separator: Color(red: 0.160, green: 0.290, blue: 0.520).opacity(0.09),
    selection: Color(red: 0.275, green: 0.395, blue: 0.885).opacity(0.11),
    codeSurface: Color(red: 0.892, green: 0.924, blue: 0.970),
    textPrimary: Color(red: 0.095, green: 0.150, blue: 0.245),
    textSecondary: Color(red: 0.335, green: 0.415, blue: 0.540),
    textMuted: Color(red: 0.460, green: 0.535, blue: 0.650),
    accent: Color(red: 0.275, green: 0.395, blue: 0.885),
    accentSoft: Color(red: 0.275, green: 0.395, blue: 0.885).opacity(0.10),
    accentForeground: .white,
    success: Color(red: 0.060, green: 0.590, blue: 0.415),
    warning: Color(red: 0.850, green: 0.500, blue: 0.070),
    destructive: Color(red: 0.820, green: 0.175, blue: 0.285),
    shadow: Color(red: 0.100, green: 0.180, blue: 0.350).opacity(0.10)
  )

  static let softSage = preset(
    id: .softSage,
    name: "Soft Sage",
    caption: "Natural calm",
    colorScheme: .light,
    canvas: Color(red: 0.918, green: 0.946, blue: 0.908),
    canvasTop: Color(red: 0.965, green: 0.976, blue: 0.948),
    surface: Color(red: 0.985, green: 0.990, blue: 0.972),
    surfaceRaised: Color(red: 0.848, green: 0.892, blue: 0.828),
    border: Color(red: 0.150, green: 0.315, blue: 0.205).opacity(0.15),
    separator: Color(red: 0.150, green: 0.315, blue: 0.205).opacity(0.10),
    selection: Color(red: 0.125, green: 0.525, blue: 0.320).opacity(0.12),
    codeSurface: Color(red: 0.885, green: 0.922, blue: 0.870),
    textPrimary: Color(red: 0.105, green: 0.190, blue: 0.130),
    textSecondary: Color(red: 0.340, green: 0.460, blue: 0.370),
    textMuted: Color(red: 0.465, green: 0.570, blue: 0.490),
    accent: Color(red: 0.125, green: 0.525, blue: 0.320),
    accentSoft: Color(red: 0.125, green: 0.525, blue: 0.320).opacity(0.11),
    accentForeground: .white,
    success: Color(red: 0.080, green: 0.570, blue: 0.350),
    warning: Color(red: 0.820, green: 0.500, blue: 0.075),
    destructive: Color(red: 0.800, green: 0.190, blue: 0.250),
    shadow: Color(red: 0.100, green: 0.260, blue: 0.150).opacity(0.09)
  )

  static let sunrise = preset(
    id: .sunrise,
    name: "Sunrise",
    caption: "Peach & gold",
    colorScheme: .light,
    canvas: Color(red: 0.985, green: 0.928, blue: 0.858),
    canvasTop: Color(red: 1.000, green: 0.975, blue: 0.928),
    surface: Color(red: 1.000, green: 0.990, blue: 0.960),
    surfaceRaised: Color(red: 0.955, green: 0.860, blue: 0.740),
    border: Color(red: 0.450, green: 0.245, blue: 0.090).opacity(0.14),
    separator: Color(red: 0.450, green: 0.245, blue: 0.090).opacity(0.09),
    selection: Color(red: 0.865, green: 0.325, blue: 0.140).opacity(0.12),
    codeSurface: Color(red: 0.965, green: 0.892, blue: 0.798),
    textPrimary: Color(red: 0.245, green: 0.130, blue: 0.070),
    textSecondary: Color(red: 0.520, green: 0.365, blue: 0.255),
    textMuted: Color(red: 0.635, green: 0.480, blue: 0.370),
    accent: Color(red: 0.865, green: 0.325, blue: 0.140),
    accentSoft: Color(red: 0.865, green: 0.325, blue: 0.140).opacity(0.11),
    accentForeground: .white,
    success: Color(red: 0.080, green: 0.570, blue: 0.360),
    warning: Color(red: 0.885, green: 0.510, blue: 0.055),
    destructive: Color(red: 0.850, green: 0.175, blue: 0.225),
    shadow: Color(red: 0.350, green: 0.175, blue: 0.050).opacity(0.10)
  )

  static let stone = preset(
    id: .stone,
    name: "Stone",
    caption: "Quiet monochrome",
    colorScheme: .light,
    canvas: Color(red: 0.945, green: 0.949, blue: 0.957),
    canvasTop: Color(red: 0.973, green: 0.976, blue: 0.980),
    surface: .white,
    surfaceRaised: Color(red: 0.906, green: 0.914, blue: 0.933),
    border: Color(red: 0.140, green: 0.160, blue: 0.200).opacity(0.13),
    separator: Color(red: 0.140, green: 0.160, blue: 0.200).opacity(0.09),
    selection: Color(red: 0.176, green: 0.208, blue: 0.259).opacity(0.11),
    codeSurface: Color(red: 0.925, green: 0.933, blue: 0.949),
    textPrimary: Color(red: 0.086, green: 0.094, blue: 0.114),
    textSecondary: Color(red: 0.322, green: 0.345, blue: 0.400),
    textMuted: Color(red: 0.435, green: 0.463, blue: 0.522),
    accent: Color(red: 0.176, green: 0.208, blue: 0.259),
    accentSoft: Color(red: 0.176, green: 0.208, blue: 0.259).opacity(0.10),
    accentForeground: .white,
    success: Color(red: 0.071, green: 0.541, blue: 0.329),
    warning: Color(red: 0.788, green: 0.471, blue: 0.031),
    destructive: Color(red: 0.820, green: 0.173, blue: 0.231),
    shadow: Color.black.opacity(0.08)
  )

  static let githubLight = preset(
    id: .githubLight,
    name: "GitHub Light",
    caption: "Developer light",
    colorScheme: .light,
    canvas: Color(red: 0.965, green: 0.973, blue: 0.980),
    canvasTop: .white,
    surface: .white,
    surfaceRaised: Color(red: 0.918, green: 0.933, blue: 0.949),
    border: Color(red: 0.816, green: 0.843, blue: 0.871).opacity(0.92),
    separator: Color(red: 0.847, green: 0.871, blue: 0.894).opacity(0.85),
    selection: Color(red: 0.035, green: 0.412, blue: 0.855).opacity(0.10),
    codeSurface: Color(red: 0.937, green: 0.949, blue: 0.961),
    textPrimary: Color(red: 0.122, green: 0.137, blue: 0.157),
    textSecondary: Color(red: 0.365, green: 0.400, blue: 0.439),
    textMuted: Color(red: 0.490, green: 0.525, blue: 0.565),
    accent: Color(red: 0.035, green: 0.412, blue: 0.855),
    accentSoft: Color(red: 0.035, green: 0.412, blue: 0.855).opacity(0.10),
    accentForeground: .white,
    success: Color(red: 0.102, green: 0.498, blue: 0.216),
    warning: Color(red: 0.604, green: 0.404, blue: 0.000),
    destructive: Color(red: 0.812, green: 0.133, blue: 0.180),
    shadow: Color.black.opacity(0.08)
  )

  private static func preset(
    id: MacAppThemeID,
    name: String,
    caption: String,
    colorScheme: ColorScheme,
    canvas: Color,
    canvasTop: Color,
    surface: Color,
    surfaceRaised: Color,
    border: Color,
    separator: Color,
    selection: Color,
    codeSurface: Color,
    textPrimary: Color,
    textSecondary: Color,
    textMuted: Color,
    accent: Color,
    accentSoft: Color,
    accentForeground: Color,
    success: Color,
    warning: Color,
    destructive: Color,
    shadow: Color
  ) -> MacAppTheme {
    MacAppTheme(
      id: id,
      name: name,
      caption: caption,
      preferredColorScheme: colorScheme,
      palette: MacAppThemePalette(
        canvas: canvas,
        canvasTop: canvasTop,
        surface: surface,
        surfaceRaised: surfaceRaised,
        border: border,
        separator: separator,
        selection: selection,
        codeSurface: codeSurface,
        textPrimary: textPrimary,
        textSecondary: textSecondary,
        textMuted: textMuted,
        accent: accent,
        accentSoft: accentSoft,
        accentForeground: accentForeground,
        success: success,
        warning: warning,
        destructive: destructive,
        shadow: shadow
      )
    )
  }
}

@MainActor
enum MacThemeFoundation {
  static let storageKey = "mac.theme"

  static let freeThemeIDs: Set<MacAppThemeID> = [
    .githubDarkDimmed,
    .githubLight,
  ]

  static let configuration: MacAppThemeConfiguration = {
    let allThemes = MacThemes.all
    let allThemeIDs = Set(allThemes.map(\.id))

    return MacAppThemeConfiguration(
      themes: allThemes,
      defaultThemeID: .githubLight,
      storageKey: storageKey,
      proThemeIDs: allThemeIDs.subtracting(freeThemeIDs)
    )
  }()

  static let store = makeStore()

  static func isProTheme(_ themeID: MacAppThemeID) -> Bool {
    configuration.isProTheme(themeID)
  }

  static func isFreeTheme(_ themeID: MacAppThemeID) -> Bool {
    freeThemeIDs.contains(themeID)
  }

  static func makeStore(defaults: UserDefaults = .standard) -> MacAppThemeStore {
    migrateLegacyThemeID(defaults: defaults)
    return MacAppThemeStore(
      configuration: configuration,
      defaults: defaults
    )
  }

  /// BYOKchat's previous Mac theme enum persisted a few camelCase raw values.
  /// MAF uses stable kebab-case IDs, so migrate those values in place before
  /// constructing the shared theme store. The migration is intentionally
  /// idempotent and preserves all already-compatible theme IDs.
  static func migrateLegacyThemeID(defaults: UserDefaults = .standard) {
    guard let legacyID = defaults.string(forKey: storageKey) else { return }

    let migratedID: String?
    switch legacyID {
    case "githubDarkDimmed":
      migratedID = MacAppThemeID.githubDarkDimmed.rawValue
    case "morningMist":
      migratedID = MacAppThemeID.morningMist.rawValue
    case "softSage":
      migratedID = MacAppThemeID.softSage.rawValue
    case "githubLight":
      migratedID = MacAppThemeID.githubLight.rawValue
    default:
      migratedID = nil
    }

    if let migratedID {
      defaults.set(migratedID, forKey: storageKey)
    }
  }
}

nonisolated enum MacThemeAppearancePolicy: Sendable {
  static func appearanceName(
    effectiveThemeID: MacAppThemeID,
    preferredColorScheme: ColorScheme?
  ) -> NSAppearance.Name? {
    guard effectiveThemeID != .system else { return nil }
    switch preferredColorScheme {
    case .dark:
      return .darkAqua
    case .light:
      return .aqua
    case nil:
      return nil
    @unknown default:
      return nil
    }
  }
}

@MainActor
private struct MacApplicationAppearanceSyncModifier: ViewModifier {
  let themeStore: MacAppThemeStore
  let purchaseManager: PurchaseManager

  private var desiredAppearanceName: NSAppearance.Name? {
    let hasPro = purchaseManager.hasPro
    let effectiveID = themeStore.effectiveThemeID(hasPro: hasPro)
    let theme = themeStore.currentTheme(hasPro: hasPro)
    return MacThemeAppearancePolicy.appearanceName(
      effectiveThemeID: effectiveID,
      preferredColorScheme: theme.preferredColorScheme
    )
  }

  func body(content: Content) -> some View {
    content
      .onAppear {
        applyAppearance(desiredAppearanceName)
      }
      .onChange(of: desiredAppearanceName) { _, newValue in
        applyAppearance(newValue)
      }
  }

  private func applyAppearance(_ name: NSAppearance.Name?) {
    if NSApplication.shared.appearance?.name != name {
      NSApplication.shared.appearance = name.flatMap { NSAppearance(named: $0) }
    }
  }
}

extension View {
  @MainActor
  func syncMacApplicationAppearance(
    themeStore: MacAppThemeStore,
    purchaseManager: PurchaseManager
  ) -> some View {
    modifier(
      MacApplicationAppearanceSyncModifier(
        themeStore: themeStore,
        purchaseManager: purchaseManager
      )
    )
  }
}
