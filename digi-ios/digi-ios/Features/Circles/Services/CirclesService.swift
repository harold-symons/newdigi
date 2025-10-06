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

    // MARK: - RPC Helper Method
    
    private func callRPC<T: Decodable>(
        _ functionName: String,
        parameters: [String: Any] = [:],
        accessToken: String? = nil
    ) async throws -> T {
        let url = baseURL.appendingPathComponent("rest/v1/rpc/\(functionName)")
        var request = makeRequest(url: url, method: "POST", accessToken: accessToken)
        request.httpBody = try JSONSerialization.data(withJSONObject: parameters)
        
        let (data, _) = try await perform(request: request)
        return try decoder.decode(T.self, from: data)
    }
    
    // MARK: - Batch Result Model
    
    private struct BatchAddResult: Decodable {
        let addedCount: Int
        let skippedCount: Int
        let errors: [String]
        
        enum CodingKeys: String, CodingKey {
            case addedCount = "added_count"
            case skippedCount = "skipped_count"
            case errors
        }
    }
    
    // MARK: - Contacts

    func listContacts(limit: Int = 36, offset: Int = 0, search: String? = nil) async throws -> [Contact] {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }
        
        var params: [String: Any] = [
            "p_limit": limit,
            "p_offset": offset
        ]
        
        if let search = search {
            params["p_search"] = search
        }
        
        return try await callRPC(
            "rpc_list_contacts",
            parameters: params,
            accessToken: session.accessToken
        )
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
        
        return try await callRPC(
            "rpc_list_circles",
            parameters: [:],
            accessToken: session.accessToken
        )
    }

    func createCircle(name: String) async throws -> Circle {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }
        
        return try await callRPC(
            "rpc_create_circle",
            parameters: [
                "p_name": name,
                "p_description": nil as String?
            ],
            accessToken: session.accessToken
        )
    }

    func updateCircle(id: UUID, name: String) async throws {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }
        
        let _: Circle = try await callRPC(
            "rpc_update_circle",
            parameters: [
                "p_circle_id": id.uuidString,
                "p_name": name,
                "p_description": nil as String?
            ],
            accessToken: session.accessToken
        )
    }

    func deleteCircle(id: UUID) async throws {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }
        
        let _: Bool = try await callRPC(
            "rpc_delete_circle",
            parameters: ["p_circle_id": id.uuidString],
            accessToken: session.accessToken
        )
    }

    // MARK: - Memberships

    func listMembers(circleID: UUID) async throws -> [Contact] {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }
        
        return try await callRPC(
            "rpc_list_circle_members",
            parameters: ["p_circle_id": circleID.uuidString],
            accessToken: session.accessToken
        )
    }

    func addMembership(circleID: UUID, contactID: UUID) async throws {
        try await addMemberships(circleID: circleID, contactIDs: [contactID])
    }

    func addMemberships(circleID: UUID, contactIDs: [UUID]) async throws {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }
        
        let result: [BatchAddResult] = try await callRPC(
            "rpc_add_members_to_circle",
            parameters: [
                "p_circle_id": circleID.uuidString,
                "p_user_ids": contactIDs.map { $0.uuidString },
                "p_role": "member"
            ],
            accessToken: session.accessToken
        )
        
        // Log any errors but don't throw (partial success is ok)
        if let first = result.first, !first.errors.isEmpty {
            print("⚠️ Some members failed to add: \(first.errors)")
        }
    }

    func removeMembership(circleID: UUID, contactID: UUID) async throws {
        guard let session = SessionManager.shared.currentSession else {
            throw CirclesError.unauthorized
        }
        
        let _: Bool = try await callRPC(
            "rpc_remove_member_from_circle",
            parameters: [
                "p_circle_id": circleID.uuidString,
                "p_user_id": contactID.uuidString
            ],
            accessToken: session.accessToken
        )
    }

    // MARK: - Helper Methods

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
