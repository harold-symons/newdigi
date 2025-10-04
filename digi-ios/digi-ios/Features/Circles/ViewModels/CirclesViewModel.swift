import Foundation
import SwiftUI

enum SortOption {
    case recentlyAdded
    case alphabetical
}

@MainActor
final class CirclesViewModel: ObservableObject {
    // MARK: - Published State

    @Published var contacts: [Contact] = []
    @Published var circles: [Circle] = []
    @Published var selectedContacts: Set<UUID> = []
    @Published var isLoading = false
    @Published var isSelectMode = false
    @Published var searchText = "" {
        didSet {
            Task {
                try? await Task.sleep(nanoseconds: 250_000_000) // 250ms debounce
                await loadContacts(page: 0)
            }
        }
    }
    @Published var sortOption: SortOption = .recentlyAdded {
        didSet {
            sortContacts()
        }
    }
    @Published var errorMessage: String?
    @Published var showingCreateCircle = false

    // Pagination
    @Published var hasMoreContacts = true
    private var currentPage = 0
    private let pageSize = 36

    // Drag state
    @Published var draggedContactIDs: [UUID] = []
    @Published var targetCircleID: UUID?

    // Service
    private let service: CirclesServing

    // MARK: - Initialization

    init(service: CirclesServing? = nil) {
        if let service = service {
            self.service = service
        } else {
            guard let config = try? SupabaseConfiguration.fromBundle() else {
                self.service = CirclesServiceFallback()
                self.errorMessage = "Configuration missing"
                return
            }
            self.service = CirclesService(
                baseURL: config.url,
                anonKey: config.anonKey
            )
        }
    }

    // MARK: - Data Loading

    func loadInitialData() async {
        isLoading = true
        defer { isLoading = false }

        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadCircles() }
            group.addTask { await self.loadContacts(page: 0) }
        }
    }

    func loadContacts(page: Int = 0) async {
        do {
            let newContacts = try await service.listContacts(
                limit: pageSize,
                offset: page * pageSize,
                search: searchText.isEmpty ? nil : searchText
            )

            if page == 0 {
                contacts = newContacts
            } else {
                contacts.append(contentsOf: newContacts)
            }
            hasMoreContacts = newContacts.count == pageSize
            currentPage = page

            sortContacts()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func sortContacts() {
        switch sortOption {
        case .recentlyAdded:
            contacts.sort { $0.createdAt > $1.createdAt }
        case .alphabetical:
            contacts.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    func loadCircles() async {
        do {
            circles = try await service.listCircles()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadNextPage() async {
        guard hasMoreContacts && !isLoading else { return }
        await loadContacts(page: currentPage + 1)
    }

    // MARK: - Actions

    func addToCircle(contactIDs: [UUID], circleID: UUID) async {
        // Optimistic update
        if let index = circles.firstIndex(where: { $0.id == circleID }) {
            circles[index].memberCount += contactIDs.count
        }

        do {
            try await service.addMemberships(circleID: circleID, contactIDs: contactIDs)

            // Success haptic
            #if os(iOS)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            #endif

            // Clear selection
            selectedContacts.removeAll()
            isSelectMode = false
        } catch {
            // Revert optimistic update
            if let index = circles.firstIndex(where: { $0.id == circleID }) {
                circles[index].memberCount -= contactIDs.count
            }
            errorMessage = LocalizedStrings.Circles.couldntAddToCircle

            #if os(iOS)
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            #endif
        }
    }

    func createCircle(name: String, withContactIDs contactIDs: [UUID] = []) async -> Circle? {
        guard name.count >= 2 && name.count <= 30 else {
            errorMessage = LocalizedStrings.Circles.circleNameTooShort
            return nil
        }

        do {
            let circle = try await service.createCircle(name: name)
            circles.insert(circle, at: 0)

            // Add members if any
            if !contactIDs.isEmpty {
                await addToCircle(contactIDs: contactIDs, circleID: circle.id)
            }

            return circle
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func createContact(name: String, avatarURL: String? = nil) async {
        do {
            let contact = try await service.createContact(name: name, avatarURL: avatarURL)
            contacts.insert(contact, at: 0)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteCircle(_ circleID: UUID) async {
        circles.removeAll { $0.id == circleID }

        do {
            try await service.deleteCircle(id: circleID)
        } catch {
            await loadCircles() // Reload on error
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Selection

    func toggleSelection(_ contactID: UUID) {
        if selectedContacts.contains(contactID) {
            selectedContacts.remove(contactID)
        } else {
            selectedContacts.insert(contactID)
        }
    }

    func toggleSelectMode() {
        isSelectMode.toggle()
        if !isSelectMode {
            selectedContacts.removeAll()
        }
    }

    // MARK: - Drag & Drop

    func startDrag(contactIDs: [UUID]) {
        draggedContactIDs = contactIDs
    }

    func endDrag() {
        draggedContactIDs = []
        targetCircleID = nil
    }

    func setDropTarget(_ circleID: UUID?) {
        targetCircleID = circleID
    }
}

// MARK: - Fallback Service

private struct CirclesServiceFallback: CirclesServing {
    func listContacts(limit: Int, offset: Int, search: String?) async throws -> [Contact] {
        throw CirclesError.unauthorized
    }

    func createContact(name: String, avatarURL: String?) async throws -> Contact {
        throw CirclesError.unauthorized
    }

    func updateContact(id: UUID, name: String, avatarURL: String?) async throws {
        throw CirclesError.unauthorized
    }

    func deleteContact(id: UUID) async throws {
        throw CirclesError.unauthorized
    }

    func listCircles() async throws -> [Circle] {
        throw CirclesError.unauthorized
    }

    func createCircle(name: String) async throws -> Circle {
        throw CirclesError.unauthorized
    }

    func updateCircle(id: UUID, name: String) async throws {
        throw CirclesError.unauthorized
    }

    func deleteCircle(id: UUID) async throws {
        throw CirclesError.unauthorized
    }

    func listMembers(circleID: UUID) async throws -> [Contact] {
        throw CirclesError.unauthorized
    }

    func addMembership(circleID: UUID, contactID: UUID) async throws {
        throw CirclesError.unauthorized
    }

    func addMemberships(circleID: UUID, contactIDs: [UUID]) async throws {
        throw CirclesError.unauthorized
    }

    func removeMembership(circleID: UUID, contactID: UUID) async throws {
        throw CirclesError.unauthorized
    }
}
