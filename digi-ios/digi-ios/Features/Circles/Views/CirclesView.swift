import SwiftUI

struct CirclesView: View {
    @StateObject private var viewModel = CirclesViewModel()
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ColorPalette {
        ColorPalette(colorScheme: colorScheme)
    }

    private let gridColumns = [
        GridItem(.adaptive(minimum: 100, maximum: 120), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                // Background with texture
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

                VStack(spacing: 0) {
                    // Header with search and sort
                    VStack(spacing: 12) {
                        HStack {
                            Text(LocalizedStrings.Circles.title)
                                .font(.custom("Georgia", size: 32))
                                .kerning(0.8)
                                .foregroundStyle(palette.text)

                            Spacer()

                            // Sort menu
                            if !viewModel.isSelectMode {
                                Menu {
                                    Button {
                                        viewModel.sortOption = .recentlyAdded
                                    } label: {
                                        Label(LocalizedStrings.Circles.sortRecentlyAdded,
                                              systemImage: viewModel.sortOption == .recentlyAdded ? "checkmark" : "")
                                    }

                                    Button {
                                        viewModel.sortOption = .alphabetical
                                    } label: {
                                        Label(LocalizedStrings.Circles.sortAlphabetical,
                                              systemImage: viewModel.sortOption == .alphabetical ? "checkmark" : "")
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.up.arrow.down")
                                            .font(.system(size: 13, weight: .medium))
                                        Text(LocalizedStrings.Circles.sort)
                                            .font(.system(size: 15, weight: .medium))
                                    }
                                    .foregroundStyle(Color.primary)
                                }

                                Button(LocalizedStrings.Circles.select) {
                                    viewModel.toggleSelectMode()
                                }
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Color.digiAccent)
                                .padding(.leading, 12)
                            } else {
                                Button(LocalizedStrings.Circles.done) {
                                    viewModel.toggleSelectMode()
                                }
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color.digiAccent)
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 16)

                        // Search field
                        HStack(spacing: 12) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(palette.meta)

                            TextField(LocalizedStrings.Circles.searchPlaceholder, text: $viewModel.searchText)
                                .font(.system(size: 17, weight: .regular))
                                .foregroundStyle(palette.text)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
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
                        .padding(.horizontal, 24)
                    }

                    // People Grid
                    ScrollView {
                        LazyVGrid(columns: gridColumns, spacing: 12) {
                            // Contact cards
                            ForEach(viewModel.contacts) { contact in
                                ContactCard(
                                    contact: contact,
                                    isSelected: viewModel.selectedContacts.contains(contact.id),
                                    isSelectMode: viewModel.isSelectMode,
                                    palette: palette
                                )
                                .onTapGesture {
                                    if viewModel.isSelectMode {
                                        viewModel.toggleSelection(contact.id)
                                    }
                                }
                                .onAppear {
                                    // Pagination
                                    if contact.id == viewModel.contacts.last?.id {
                                        Task {
                                            await viewModel.loadNextPage()
                                        }
                                    }
                                }
                            }
                        }
                        .padding(24)
                        .padding(.bottom, 180) // Space for dock
                    }

                    Spacer()
                }

                // Circles Dock (bottom)
                VStack {
                    Spacer()

                    CirclesDock(viewModel: viewModel, palette: palette)
                }
            }
            .overlay {
                if viewModel.isLoading && viewModel.contacts.isEmpty {
                    LoadingView()
                }
            }
            .sheet(isPresented: $viewModel.showingCreateCircle) {
                CreateCircleSheet(viewModel: viewModel, palette: palette)
            }
            .alert(LocalizedStrings.General.errorTitle,
                   isPresented: Binding(
                       get: { viewModel.errorMessage != nil },
                       set: { if !$0 { viewModel.errorMessage = nil } }
                   ),
                   presenting: viewModel.errorMessage) { _ in
                Button(LocalizedStrings.General.dismiss, role: .cancel) {
                    viewModel.errorMessage = nil
                }
            } message: { error in
                Text(error)
            }
            .task {
                await viewModel.loadInitialData()
            }
        }
    }
}

// MARK: - Loading View

private struct LoadingView: View {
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

// MARK: - Preview

#Preview {
    CirclesView()
}
