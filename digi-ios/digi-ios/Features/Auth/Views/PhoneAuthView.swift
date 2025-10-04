import SwiftUI

struct EmailAuthView: View {
    @StateObject private var viewModel = EmailAuthViewModel()
    var onAuthenticated: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var focusedField: Field?

    private enum Field {
        case email
        case password
        case name
    }

    private var palette: ColorPalette {
        ColorPalette(colorScheme: colorScheme)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                background

                VStack(alignment: .leading, spacing: 24) {
                    Text("digi")
                        .font(.custom("Times New Roman", size: 42))
                        .kerning(1.1)
                        .padding(.top, 60)
                        .shadow(color: colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.3), radius: 3, x: 1, y: 1)
                        .shadow(color: colorScheme == .dark ? Color.black.opacity(0.4) : Color.white.opacity(0.8), radius: 3, x: -1, y: -1)

                    VStack(alignment: .leading, spacing: 28) {
                        header

                        ModeToggle(mode: $viewModel.mode, palette: palette) {
                            viewModel.switchMode(to: $0)
                            switch $0 {
                            case .signIn:
                                focusedField = .email
                            case .signUp:
                                focusedField = .name
                            }
                        }

                        VStack(spacing: 18) {
                            TextField(LocalizedStrings.Auth.emailPlaceholder, text: $viewModel.email)
                                .keyboardType(.emailAddress)
                                .textContentType(.username)
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                                .textFieldStyle(DigiTextFieldStyle(palette: palette))
                                .focused($focusedField, equals: .email)

                            SecureField(LocalizedStrings.Auth.passwordPlaceholder, text: $viewModel.password)
                                .textContentType(.password)
                                .textFieldStyle(DigiTextFieldStyle(palette: palette))
                                .focused($focusedField, equals: .password)

                            if viewModel.mode == .signUp {
                                VStack(alignment: .leading, spacing: 12) {
                                    TextField(LocalizedStrings.Auth.nameFieldPlaceholder, text: $viewModel.fullName)
                                        .textContentType(.name)
                                        .textFieldStyle(DigiTextFieldStyle(palette: palette))
                                        .focused($focusedField, equals: .name)

                                    Text(LocalizedStrings.Auth.nameNotice)
                                        .font(.system(size: 13, weight: .regular))
                                        .foregroundStyle(palette.meta)

                                    Text(LocalizedStrings.Auth.passwordRequirement)
                                        .font(.system(size: 13, weight: .regular))
                                        .foregroundStyle(palette.meta)
                                }
                            }
                        }

                        Button(viewModel.mode.buttonTitle) {
                            viewModel.submit()
                        }
                        .buttonStyle(DigiPrimaryButtonStyle(palette: palette))
                        .disabled(viewModel.isLoading)

                        TogglePrompt(mode: viewModel.mode, palette: palette) {
                            let target: EmailAuthViewModel.Mode = viewModel.mode == .signIn ? .signUp : .signIn
                            viewModel.switchMode(to: target)
                            focusedField = target == .signIn ? .email : .name
                        }
                    }
                    .padding(24)
                    .background(cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: colorScheme == .dark ? Color.black.opacity(0.6) : Color.black.opacity(0.08), radius: 12, x: 0, y: 6)
                    .shadow(color: colorScheme == .dark ? Color.clear : Color.white.opacity(0.6), radius: 1, x: 0, y: -1)

                    if let error = viewModel.errorMessage {
                        ErrorBanner(message: error, palette: palette)
                    }

                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)

                if viewModel.isLoading {
                    LoadingOverlay()
                }
            }
        }
        .onAppear {
            focusedField = .email
        }
        .onChange(of: viewModel.didAuthenticate) { didAuthenticate in
            guard didAuthenticate else { return }
            viewModel.didAuthenticate = false
            onAuthenticated?()
        }
    }

    private var background: some View {
        ZStack {
            palette.background

            RadialGradient(
                colors: [
                    colorScheme == .dark ? Color.white.opacity(0.01) : Color.black.opacity(0.02),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 50,
                endRadius: 600
            )
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(LocalizedStrings.Auth.welcomeTitle)
                .font(.custom("Georgia", size: 28))
                .kerning(0.7)
                .foregroundStyle(palette.text)

            Text(LocalizedStrings.Auth.emailSubtitle)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(palette.meta)
                .lineSpacing(4)
        }
    }

    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.card)

            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            colorScheme == .dark ? Color.white.opacity(0.02) : Color.white.opacity(0.4),
                            Color.clear,
                            colorScheme == .dark ? Color.black.opacity(0.1) : Color.black.opacity(0.02)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }
}

private struct ModeToggle: View {
    @Binding var mode: EmailAuthViewModel.Mode
    let palette: ColorPalette
    let onSelection: (EmailAuthViewModel.Mode) -> Void

    var body: some View {
        HStack(spacing: 12) {
            toggleButton(for: .signIn)
            toggleButton(for: .signUp)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(palette.field)
        )
    }

    private func toggleButton(for mode: EmailAuthViewModel.Mode) -> some View {
        Button {
            onSelection(mode)
        } label: {
            Text(mode == .signIn ? LocalizedStrings.Auth.signInTab : LocalizedStrings.Auth.signUpTab)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(self.mode == mode ? Color.digiAccent : palette.meta)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(self.mode == mode ? Color.digiAccent.opacity(colorScheme == .dark ? 0.25 : 0.12) : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    @Environment(\.colorScheme) private var colorScheme
}

private struct TogglePrompt: View {
    let mode: EmailAuthViewModel.Mode
    let palette: ColorPalette
    let action: () -> Void

    var body: some View {
        let prompt = mode.togglePrompt

        HStack(spacing: 6) {
            Text(prompt.title)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(palette.meta)

            Button(prompt.action, action: action)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.digiAccent)
        }
    }
}

private struct ErrorBanner: View {
    let message: String
    let palette: ColorPalette

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.error)
            Text(message)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(palette.error)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(palette.error.opacity(0.08))

                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.1),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.error.opacity(0.3), lineWidth: 1)
        )
        .shadow(color: palette.error.opacity(0.2), radius: 8, x: 0, y: 4)
    }
}

private struct LoadingOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.2)
                .ignoresSafeArea()

            ProgressView()
                .progressViewStyle(.circular)
                .tint(Color.digiAccent)
        }
    }
}

#Preview {
    EmailAuthView()
}
