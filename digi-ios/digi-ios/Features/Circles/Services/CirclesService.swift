import Foundation

// MARK: - Protocol

protocol CirclesServing {
    // Contacts
    func listContacts(limit: Int, offset: Int, search: String?) async throws -> [Contact]
    func createContact(name: String, avatarURL: String?) async throws -> Contact
    func updateContact(id: UUID, name: String, avatarURL: String?) async throws
    func deleteContact(id: UUID) async throws

    // Circles
    func listCircles() async throws -> [Circle]
    func createCircle(name: String) async throws -> Circle
    func updateCircle(id: UUID, name: String) async throws
    func deleteCircle(id: UUID) async throws

    // Memberships
    func listMembers(circleID: UUID) async throws -> [Contact]
    func addMembership(circleID: UUID, contactID: UUID) async throws
    func addMemberships(circleID: UUID, contactIDs: [UUID]) async throws
    func removeMembership(circleID: UUID, contactID: UUID) async throws
}

// MARK: - Errors

enum CirclesError: LocalizedError {
    case unauthorized
    case invalidResponse
    case duplicateCircleName
    case server(message: String)

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "You must be signed in to manage circles."
        case .invalidResponse:
            return "Unexpected response from server."
        case .duplicateCircleName:
            return "A circle with this name already exists."
        case .server(let message):
            return message
        }
    }
}

// MARK: - Service Implementation

final class CirclesService: CirclesServing {
    private let baseURL: URL
    private let anonKey: String
    private let urlSession: URLSession
    private let decoder: JSONDecoder

    private static let fractionalSecondsFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let standardFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    init(baseURL: URL, anonKey: String, urlSession: URLSession = .shared) {
        self.baseURL = baseURL
        self.anonKey = anonKey
        self.urlSession = urlSession
        self.decoder = Self.makeDecoder()
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder -> Date in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)

            if let date = fractionalSecondsFormatter.date(from: value) ?? standardFormatter.date(from: value) {
                return date
            }

            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO8601 date string: \(value)")
        }
        return decoder
    }

    // MARK: - Contacts

    func listContacts(limit: Int = 36, offset: Int = 0, search: String? = nil) async throws -> [Contact] {
        var urlString = "rest/v1/users?select=*&limit=\(limit)&offset=\(offset)&order=created_at.desc"
        if let search = search, !search.isEmpty {
            urlString += "&name=ilike.*\(search)*"
        }
        if let userID = currentUserID() {
            urlString += "&id=neq.\(userID.uuidString)"
        }

        guard let url = URL(string: urlString, relativeTo: baseURL) else {
            throw CirclesError.invalidResponse
        }

        let accessToken = SessionManager.shared.currentSession?.accessToken
        let request = makeRequest(url: url, method: "GET", accessToken: accessToken)
        let (data, _) = try await perform(request: request)
        return try decoder.decode([Contact].self, from: data)
    }

    func createContact(name: String, avatarURL: String? = nil) async throws -> Contact {
        throw CirclesError.server(message: "Creating contacts is not supported in the current schema.")
    }

    func updateContact(id: UUID, name: String, avatarURL: String?) async throws {
        throw CirclesError.server(message: "Updating contacts is not supported in the current schema.")
    }

    func deleteContact(id: UUID) async throws {
        throw CirclesError.server(message: "Deleting contacts is not supported in the current schema.")
    }

    // MARK: - Circles

    func listCircles() async throws -> [Circle] {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }

        let url = baseURL.appendingPathComponent("rest/v1/circles?select=id,owner_id,name,description,created_at,updated_at,circle_memberships(count)&order=created_at.desc")
        let request = makeRequest(url: url, method: "GET", accessToken: session.accessToken)
        let (data, _) = try await perform(request: request)
        return try decoder.decode([Circle].self, from: data)
    }

    func createCircle(name: String) async throws -> Circle {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }

        guard let ownerID = currentUserID() else {
            throw CirclesError.server(message: "Missing authenticated user. Please sign in again.")
        }

        let url = baseURL.appendingPathComponent("rest/v1/circles")
        var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)
        request.addValue("return=representation", forHTTPHeaderField: "Prefer")

        let body: [String: Any] = [
            "name": name,
            "owner_id": ownerID.uuidString
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await perform(request: request)
        let circles = try decoder.decode([Circle].self, from: data)
        guard let circle = circles.first else {
            throw CirclesError.invalidResponse
        }
        return circle
    }

    func updateCircle(id: UUID, name: String) async throws {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }

        let url = baseURL.appendingPathComponent("rest/v1/circles?id=eq.\(id.uuidString)")
        var request = makeRequest(url: url, method: "PATCH", accessToken: session.accessToken)

        let body: [String: Any] = ["name": name]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await perform(request: request)
    }

    func deleteCircle(id: UUID) async throws {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }

        let url = baseURL.appendingPathComponent("rest/v1/circles?id=eq.\(id.uuidString)")
        let request = makeRequest(url: url, method: "DELETE", accessToken: session.accessToken)
        _ = try await perform(request: request)
    }

    // MARK: - Memberships

    func listMembers(circleID: UUID) async throws -> [Contact] {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }

        let url = baseURL.appendingPathComponent("rest/v1/circle_memberships?select=users(*)&circle_id=eq.\(circleID.uuidString)")
        let request = makeRequest(url: url, method: "GET", accessToken: session.accessToken)
        let (data, _) = try await perform(request: request)
        let memberships = try decoder.decode([CircleMembershipUserResponse].self, from: data)
        return memberships.compactMap { $0.user }
    }

    func addMembership(circleID: UUID, contactID: UUID) async throws {
        try await addMemberships(circleID: circleID, contactIDs: [contactID])
    }

    func addMemberships(circleID: UUID, contactIDs: [UUID]) async throws {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }

        let url = baseURL.appendingPathComponent("rest/v1/circle_memberships")
        var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)

        let addedBy = currentUserID()?.uuidString
        let memberships = contactIDs.map { contactID -> [String: Any] in
            var membership: [String: Any] = [
                "circle_id": circleID.uuidString,
                "user_id": contactID.uuidString
            ]
            if let addedBy {
                membership["added_by"] = addedBy
            }
            return membership
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: memberships)
        _ = try await perform(request: request)
    }

    func removeMembership(circleID: UUID, contactID: UUID) async throws {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }

        let url = baseURL.appendingPathComponent("rest/v1/circle_memberships?circle_id=eq.\(circleID.uuidString)&user_id=eq.\(contactID.uuidString)")
        let request = makeRequest(url: url, method: "DELETE", accessToken: session.accessToken)
        _ = try await perform(request: request)
    }

    // MARK: - Helper Methods

    private struct CircleMembershipUserResponse: Decodable {
        let user: Contact?

        enum CodingKeys: String, CodingKey {
            case user = "users"
        }
    }

    private func currentUserID() -> UUID? {
        if let uuid = SessionManager.shared.currentSession?.userUUID {
            return uuid
        }

        guard let token = SessionManager.shared.currentSession?.accessToken else { return nil }
        let segments = token.split(separator: ".")
        guard segments.count >= 2 else { return nil }

        var payload = String(segments[1])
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

    private func makeRequest(url: URL, method: String, accessToken: String? = nil) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue(anonKey, forHTTPHeaderField: "apikey")
        if let accessToken = accessToken {
            request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func perform(request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await urlSession.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw CirclesError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            if let errorDict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let message = errorDict["message"] as? String {
                throw CirclesError.server(message: message)
            }
            if let message = String(data: data, encoding: .utf8), !message.isEmpty {
                throw CirclesError.server(message: message)
            }
            throw CirclesError.invalidResponse
        }
        return (data, httpResponse)
    }
}
