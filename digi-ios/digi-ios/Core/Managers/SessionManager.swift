import Foundation

@MainActor
final class SessionManager: ObservableObject {
    static let shared = SessionManager()

    @Published private(set) var isAuthenticated: Bool = false

    nonisolated(unsafe) private(set) var currentSession: SupabaseSession?

    private init() {
        loadSession()
    }

    func setSession(_ session: SupabaseSession) {
        self.currentSession = session
        self.isAuthenticated = true
        saveSession(session)
    }

    func clearSession() {
        self.currentSession = nil
        self.isAuthenticated = false
        UserDefaults.standard.removeObject(forKey: "supabase_session")
    }

    private func saveSession(_ session: SupabaseSession) {
        if let encoded = try? JSONEncoder().encode(session) {
            UserDefaults.standard.set(encoded, forKey: "supabase_session")
        }
    }

    private func loadSession() {
        guard let data = UserDefaults.standard.data(forKey: "supabase_session"),
              let session = try? JSONDecoder().decode(SupabaseSession.self, from: data) else {
            return
        }
        self.currentSession = session
        self.isAuthenticated = true
    }
}
