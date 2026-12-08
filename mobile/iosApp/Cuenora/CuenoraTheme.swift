import SwiftUI

struct CuenoraTheme {
    let canvas: Color
    let mutedSurface: Color
    let text: Color
    let secondaryText: Color
    let accent: Color
    let controlBorder: Color
    let actionFill: Color
    let actionText: Color

    init(_ scheme: ColorScheme) {
        let dark = scheme == .dark
        canvas = Self.color(dark ? 0x040B16 : 0xFFFFFF)
        mutedSurface = Self.color(dark ? 0x143770 : 0xE9F0FB)
        text = Self.color(dark ? 0xE9F0FB : 0x0B1E3D)
        secondaryText = Self.color(dark ? 0x9BBBED : 0x18448B)
        accent = Self.color(dark ? 0x9BBBED : 0x1F57B2)
        controlBorder = Self.color(dark ? 0x74A0E7 : 0x1F57B2)
        actionFill = Self.color(dark ? 0x9BBBED : 0x2466D1)
        actionText = Self.color(dark ? 0x040B16 : 0xFFFFFF)
    }

    private static func color(_ rgb: UInt32) -> Color {
        Color(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }
}

enum CuenoraType {
    static let heading = Font.custom("BodoniModa-Regular", size: 32, relativeTo: .title)
    static let body = Font.custom("IBMPlexMono-Regular", size: 16, relativeTo: .body)
    static let accountBalance = Font.custom("IBMPlexMono-Regular", size: 20, relativeTo: .title3)
    static let recordedBalance = Font.custom("IBMPlexMono-Regular", size: 28, relativeTo: .title)
}

struct CuenoraNotice: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        let theme = CuenoraTheme(colorScheme)
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .foregroundStyle(theme.text)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .foregroundStyle(theme.secondaryText)
        }
        .font(CuenoraType.body)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.mutedSurface, in: RoundedRectangle(cornerRadius: 12))
    }
}
