import Foundation

struct SupabaseSession: Codable {
    struct User: Codable {
        let id: String
    }

    let accessToken: String
    let refreshToken: String
    let tokenType: String
    let expiresIn: Int
    let user: User?

    var userUUID: UUID? {
        guard let id = user?.id else { return nil }
        return UUID(uuidString: id)
    }

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case user
    }
}

struct SupabaseConfiguration {
    let url: URL
    let anonKey: String

    static func fromBundle(bundle: Bundle = .main) throws -> SupabaseConfiguration {
        if let configuration = try configurationFromPlist(named: "SupabaseConfig", bundle: bundle) {
            return configuration
        }

        guard
            let urlString = bundle.object(forInfoDictionaryKey: "SUPABASE_URL") as? String,
            let anonKey = bundle.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String,
            let url = URL(string: urlString)
        else {
            throw SupabaseAuthError.missingConfiguration
        }
        return SupabaseConfiguration(url: url, anonKey: anonKey)
    }

    private static func configurationFromPlist(named name: String, bundle: Bundle) throws -> SupabaseConfiguration? {
        guard let fileURL = bundle.url(forResource: name, withExtension: "plist") else { return nil }
        let data = try Data(contentsOf: fileURL)
        let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        guard
            let dictionary = plist as? [String: Any],
            let urlString = dictionary["SUPABASE_URL"] as? String,
            let anonKey = dictionary["SUPABASE_ANON_KEY"] as? String,
            let url = URL(string: urlString)
        else {
            return nil
        }
        return SupabaseConfiguration(url: url, anonKey: anonKey)
    }
}

enum SupabaseAuthError: LocalizedError {
    case missingConfiguration
    case invalidResponse
    case server(message: String)

    var errorDescription: String? {
        switch self {
        case .missingConfiguration:
            return "Supabase credentials are missing. Provide SUPABASE_URL and SUPABASE_ANON_KEY via SupabaseConfig.plist or Info.plist."
        case .invalidResponse:
            return "Unexpected response from Supabase."
        case let .server(message):
            return message
        }
    }
}

private struct SupabaseErrorResponse: Decodable {
    let message: String
}

private struct SupabaseSessionEnvelope: Decodable {
    let session: SupabaseSession?
}

private struct EmailSignUpRequest: Encodable {
    struct Metadata: Encodable {
        let fullName: String

        enum CodingKeys: String, CodingKey {
            case fullName = "full_name"
        }
    }

    let email: String
    let password: String
    let data: Metadata
}

private struct EmailSignInRequest: Encodable {
    let email: String
    let password: String
}

protocol SupabaseAuthServing {
    func signUp(email: String, password: String, fullName: String) async throws -> SupabaseSession
    func signIn(email: String, password: String) async throws -> SupabaseSession
}

final class SupabaseAuthService: SupabaseAuthServing {
    private let configuration: SupabaseConfiguration
    private let urlSession: URLSession
    private static let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    init(configuration: SupabaseConfiguration? = nil, urlSession: URLSession = .shared) throws {
        if let configuration {
            self.configuration = configuration
        } else {
            self.configuration = try SupabaseConfiguration.fromBundle()
        }
        self.urlSession = urlSession
    }

    func signUp(email: String, password: String, fullName: String) async throws -> SupabaseSession {
        let request = try makeRequest(
            path: "auth/v1/signup",
            body: EmailSignUpRequest(email: email, password: password, data: .init(fullName: fullName))
        )
        let (data, _) = try await perform(request: request, expectingBody: true)
        let session = try decodeSession(from: data)
        try await upsertUserRecord(session: session, fullName: fullName)
        return session
    }

    func signIn(email: String, password: String) async throws -> SupabaseSession {
        let request = try makeRequest(
            path: "auth/v1/token?grant_type=password",
            body: EmailSignInRequest(email: email, password: password)
        )
        let (data, _) = try await perform(request: request, expectingBody: true)
        return try decodeSession(from: data)
    }

    private func decodeSession(from data: Data) throws -> SupabaseSession {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        if let session = try? decoder.decode(SupabaseSession.self, from: data) {
            return session
        }

        if let envelope = try? decoder.decode(SupabaseSessionEnvelope.self, from: data), let session = envelope.session {
            return session
        }

        throw SupabaseAuthError.invalidResponse
    }

    private func makeRequest(path: String, method: String = "POST", additionalHeaders: [String: String] = [:], body: Encodable) throws -> URLRequest {
        var request = URLRequest(url: configuration.url.appendingPathComponent(path))
        request.httpMethod = method
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue(configuration.anonKey, forHTTPHeaderField: "apikey")
        additionalHeaders.forEach { request.addValue($0.value, forHTTPHeaderField: $0.key) }
        let encoder = JSONEncoder()
        request.httpBody = try encoder.encode(body)
        return request
    }

    private func perform(request: URLRequest, expectingBody: Bool = false) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await urlSession.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SupabaseAuthError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            if let error = try? JSONDecoder().decode(SupabaseErrorResponse.self, from: data) {
                throw SupabaseAuthError.server(message: error.message)
            }
            if
                let jsonObject = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                let message = jsonObject["message"] as? String ?? jsonObject["error_description"] as? String
            {
                throw SupabaseAuthError.server(message: message)
            }
            if let message = String(data: data, encoding: .utf8), !message.isEmpty {
                throw SupabaseAuthError.server(message: message)
            }
            throw SupabaseAuthError.invalidResponse
        }
        return (expectingBody ? data : Data(), httpResponse)
    }

    private func upsertUserRecord(session: SupabaseSession, fullName: String) async throws {
        guard let userID = userID(from: session) else { return }

        let insertURL = configuration.url.appendingPathComponent("rest/v1/users?on_conflict=id")
        var request = URLRequest(url: insertURL)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue(configuration.anonKey, forHTTPHeaderField: "apikey")
        request.addValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        request.addValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")

        let payload: [[String: Any]] = [[
            "id": userID.uuidString,
            "name": fullName,
            "updated_at": Self.iso8601Formatter.string(from: Date())
        ]]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await urlSession.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SupabaseAuthError.invalidResponse
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            if let error = try? JSONDecoder().decode(SupabaseErrorResponse.self, from: data) {
                throw SupabaseAuthError.server(message: error.message)
            }
            if let message = String(data: data, encoding: .utf8), !message.isEmpty {
                throw SupabaseAuthError.server(message: message)
            }
            throw SupabaseAuthError.invalidResponse
        }
    }

    private func userID(from session: SupabaseSession) -> UUID? {
        if let uuid = session.userUUID {
            return uuid
        }

        let components = session.accessToken.split(separator: ".")
        guard components.count >= 2 else { return nil }

        var payload = String(components[1])
        payload = payload.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let padding = payload.count % 4
        if padding > 0 {
            payload += String(repeating: "=", count: 4 - padding)
        }

        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        if let subject = json["sub"] as? String ?? json["user_id"] as? String {
            return UUID(uuidString: subject)
        }

        return nil
    }
}

struct SupabaseAuthServiceFallback: SupabaseAuthServing {
    func signUp(email: String, password: String, fullName: String) async throws -> SupabaseSession {
        throw SupabaseAuthError.missingConfiguration
    }

    func signIn(email: String, password: String) async throws -> SupabaseSession {
        throw SupabaseAuthError.missingConfiguration
    }
}
