import SwiftUI

@MainActor
final class EmailAuthViewModel: ObservableObject {
    enum Mode: String {
        case signIn
        case signUp

        var buttonTitle: String {
            switch self {
            case .signIn:
                return LocalizedStrings.Auth.signInButton
            case .signUp:
                return LocalizedStrings.Auth.createAccountButton
            }
        }

        var togglePrompt: (title: String, action: String) {
            switch self {
            case .signIn:
                return (LocalizedStrings.Auth.needAccountPrompt, LocalizedStrings.Auth.toggleToSignUp)
            case .signUp:
                return (LocalizedStrings.Auth.haveAccountPrompt, LocalizedStrings.Auth.toggleToSignIn)
            }
        }
    }

    @Published var mode: Mode = .signIn
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var fullName: String = ""
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var didAuthenticate = false

    private let service: SupabaseAuthServing
    private let sessionManager: SessionManager

    init(service: SupabaseAuthServing? = nil, sessionManager: SessionManager? = nil) {
        self.sessionManager = sessionManager ?? SessionManager.shared
        if let service {
            self.service = service
        } else if let resolved = try? SupabaseAuthService() {
            self.service = resolved
        } else {
            self.service = SupabaseAuthServiceFallback()
            self.errorMessage = SupabaseAuthError.missingConfiguration.errorDescription
        }
    }

    func submit() {
        errorMessage = nil

        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedEmail.isValidEmail else {
            errorMessage = LocalizedStrings.Errors.invalidEmail
            return
        }

        guard password.count >= 8 else {
            errorMessage = LocalizedStrings.Errors.passwordTooShort
            return
        }

        let trimmedName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        if mode == .signUp && trimmedName.isEmpty {
            errorMessage = LocalizedStrings.Errors.enterName
            return
        }

        isLoading = true

        Task {
            do {
                let session: SupabaseSession
                switch mode {
                case .signIn:
                    session = try await service.signIn(email: trimmedEmail, password: password)
                case .signUp:
                    session = try await service.signUp(email: trimmedEmail, password: password, fullName: trimmedName)
                }

                await MainActor.run {
                    sessionManager.setSession(session)
                    isLoading = false
                    didAuthenticate = true
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    func switchMode(to newMode: Mode) {
        guard mode != newMode else { return }
        mode = newMode
        errorMessage = nil
        isLoading = false
        if mode == .signIn {
            fullName = ""
        }
    }
}

private extension String {
    var isValidEmail: Bool {
        let pattern = "^[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}$"
        return range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
