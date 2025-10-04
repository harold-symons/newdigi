import SwiftUI

// MARK: - Color Palette

struct ColorPalette {
    let background: Color
    let card: Color
    let field: Color
    let outline: Color
    let text: Color
    let meta: Color
    let buttonText: Color
    let error: Color

    init(colorScheme: ColorScheme) {
        if colorScheme == .dark {
            background = .digiBackgroundDark
            card = .digiCardDark
            field = .digiFieldDark
            outline = .digiOutlineDark
            text = .digiBodyDark
            meta = .digiMetaDark
            buttonText = .digiButtonText
            error = .digiError
        } else {
            background = .digiBackground
            card = .digiCard
            field = .digiField
            outline = .digiOutline
            text = .digiBody
            meta = .digiMeta
            buttonText = .digiButtonText
            error = .digiError
        }
    }
}

extension Color {
    // Light mode colors
    static let digiBackground = Color(red: 0.98, green: 0.98, blue: 0.98)
    static let digiCard = Color.white
    static let digiField = Color(red: 0.97, green: 0.97, blue: 0.97)
    static let digiAccent = Color(red: 0.1, green: 0.1, blue: 0.1)
    static let digiOutline = Color(red: 0.85, green: 0.85, blue: 0.85)
    static let digiButtonText = Color.white
    static let digiMeta = Color(red: 0.4, green: 0.4, blue: 0.4)
    static let digiBody = Color(red: 0.15, green: 0.15, blue: 0.15)
    static let digiError = Color(red: 0.8, green: 0.2, blue: 0.2)

    // Dark mode colors
    static let digiBackgroundDark = Color(red: 0.05, green: 0.05, blue: 0.05)
    static let digiCardDark = Color(red: 0.12, green: 0.12, blue: 0.12)
    static let digiFieldDark = Color(red: 0.18, green: 0.18, blue: 0.18)
    static let digiOutlineDark = Color(red: 0.3, green: 0.3, blue: 0.3)
    static let digiBodyDark = Color(red: 0.92, green: 0.92, blue: 0.92)
    static let digiMetaDark = Color(red: 0.6, green: 0.6, blue: 0.6)
}

// MARK: - Text Field Style

struct DigiTextFieldStyle: TextFieldStyle {
    let palette: ColorPalette
    @Environment(\.colorScheme) private var colorScheme

    func _body(configuration: TextField<_Label>) -> some View {
        configuration
            .font(.system(size: 17, weight: .regular, design: .default))
            .foregroundStyle(palette.text)
            .padding(.vertical, 16)
            .padding(.horizontal, 20)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(palette.field)
                    .shadow(color: colorScheme == .dark ? Color.black.opacity(0.4) : Color.white.opacity(0.8), radius: 2, x: -2, y: -2)
                    .shadow(color: colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.15), radius: 2, x: 2, y: 2)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(palette.outline, lineWidth: 0.5)
            )
    }
}

// MARK: - Button Style

struct DigiPrimaryButtonStyle: ButtonStyle {
    let palette: ColorPalette
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold, design: .default))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.digiAccent)

                    if !configuration.isPressed {
                        // Top highlight (emboss effect)
                        RoundedRectangle(cornerRadius: 12)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(colorScheme == .dark ? 0.15 : 0.25),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )

                        // Inner shadow for depth
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(colorScheme == .dark ? 0.1 : 0.3), lineWidth: 1)
                            .blur(radius: 0.5)
                            .offset(y: -0.5)
                    }
                }
            )
            .shadow(color: colorScheme == .dark ? Color.black.opacity(0.6) : Color.black.opacity(0.25), radius: configuration.isPressed ? 2 : 8, x: 0, y: configuration.isPressed ? 1 : 4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .foregroundStyle(palette.buttonText)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
