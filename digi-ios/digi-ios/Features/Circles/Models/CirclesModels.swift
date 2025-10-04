import Foundation

// MARK: - Contact Model

struct Contact: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var email: String?
    var avatarURL: String?
    let createdAt: Date
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case email
        case avatarURL = "avatar_url"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

// MARK: - Circle Model

struct Circle: Identifiable, Hashable, Codable {
    let id: UUID
    let ownerID: UUID
    var name: String
    var description: String?
    var memberCount: Int
    let createdAt: Date
    let updatedAt: Date

    private struct MembershipAggregate: Codable {
        let count: Int?
    }

    enum CodingKeys: String, CodingKey {
        case id
        case ownerID = "owner_id"
        case name
        case description
        case memberCount = "member_count"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case membershipAggregate = "circle_memberships"
    }

    init(id: UUID,
         ownerID: UUID,
         name: String,
         description: String?,
         memberCount: Int,
         createdAt: Date,
         updatedAt: Date) {
        self.id = id
        self.ownerID = ownerID
        self.name = name
        self.description = description
        self.memberCount = memberCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        ownerID = try container.decode(UUID.self, forKey: .ownerID)
        name = try container.decode(String.self, forKey: .name)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt

        if let explicitCount = try container.decodeIfPresent(Int.self, forKey: .memberCount) {
            memberCount = explicitCount
        } else if var aggregateContainer = try? container.nestedUnkeyedContainer(forKey: .membershipAggregate),
                  let aggregate = try? aggregateContainer.decode(MembershipAggregate.self) {
            memberCount = aggregate.count ?? 0
        } else {
            memberCount = 0
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(ownerID, forKey: .ownerID)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(description, forKey: .description)
        try container.encode(memberCount, forKey: .memberCount)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}

// MARK: - Circle Membership

struct CircleMembership: Codable, Hashable {
    let circleID: UUID
    let userID: UUID
    let addedBy: UUID?
    let joinedAt: Date

    enum CodingKeys: String, CodingKey {
        case circleID = "circle_id"
        case userID = "user_id"
        case addedBy = "added_by"
        case joinedAt = "joined_at"
    }
}

// MARK: - Circle with Members (for detail view)

struct CircleWithMembers: Identifiable {
    let circle: Circle
    let members: [Contact]

    var id: UUID { circle.id }
}

// MARK: - View Models

struct ContactGridItem: Identifiable, Hashable {
    let contact: Contact
    var isSelected: Bool = false

    var id: UUID { contact.id }
}

// MARK: - Circle Colors

enum CircleColor: String, CaseIterable, Codable {
    case teal
    case orange
    case purple
    case blue
    case pink
    case green
    case red
    case indigo

    var displayColor: String {
        switch self {
        case .teal: return "#14B8A6"
        case .orange: return "#F97316"
        case .purple: return "#A855F7"
        case .blue: return "#3B82F6"
        case .pink: return "#EC4899"
        case .green: return "#10B981"
        case .red: return "#EF4444"
        case .indigo: return "#6366F1"
        }
    }
}
