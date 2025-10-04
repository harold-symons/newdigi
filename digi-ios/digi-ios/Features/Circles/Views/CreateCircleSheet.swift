import SwiftUI

struct CreateCircleSheet: View {
    @ObservedObject var viewModel: CirclesViewModel
    let palette: ColorPalette

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var circleName = ""
    @State private var isCreating = false
    @FocusState private var isFocused: Bool

    private var isValid: Bool {
        circleName.count >= 2 && circleName.count <= 30
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // Background
                palette.background
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 24) {
                    // Title
                    Text(LocalizedStrings.Circles.createCircleTitle)
                        .font(.custom("Georgia", size: 28))
                        .kerning(0.7)
                        .foregroundStyle(palette.text)
                        .padding(.top, 8)

                    // Circle name field
                    VStack(alignment: .leading, spacing: 8) {
                        TextField(LocalizedStrings.Circles.circleNamePlaceholder, text: $circleName)
                            .textFieldStyle(DigiTextFieldStyle(palette: palette))
                            .focused($isFocused)
                            .submitLabel(.done)
                            .onSubmit {
                                if isValid {
                                    createCircle()
                                }
                            }

                        // Character count hint
                        HStack {
                            if !circleName.isEmpty && circleName.count < 2 {
                                Text(LocalizedStrings.Circles.circleNameTooShort)
                                    .font(.system(size: 13, weight: .regular))
                                    .foregroundStyle(palette.error)
                            }

                            Spacer()

                            Text("\(circleName.count)/30")
                                .font(.system(size: 13, weight: .regular))
                                .foregroundStyle(palette.meta)
                        }
                        .padding(.horizontal, 4)
                    }

                    Spacer()

                    // Buttons
                    VStack(spacing: 12) {
                        Button(LocalizedStrings.Circles.createEmptyCircle) {
                            createCircle()
                        }
                        .buttonStyle(DigiPrimaryButtonStyle(palette: palette))
                        .disabled(!isValid || isCreating)
                        .opacity(isValid && !isCreating ? 1.0 : 0.5)

                        Button(LocalizedStrings.Circles.cancel) {
                            dismiss()
                        }
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(palette.meta)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                    }
                }
                .padding(24)

                // Loading overlay
                if isCreating {
                    Color.black.opacity(0.2)
                        .ignoresSafeArea()

                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(Color.digiAccent)
                }
            }
            .task {
                try? await Task.sleep(nanoseconds: 200_000_000)
                isFocused = true
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func createCircle() {
        guard isValid else { return }

        isCreating = true
        Task {
            let selectedIDs = Array(viewModel.selectedContacts)
            if await viewModel.createCircle(name: circleName, withContactIDs: selectedIDs) != nil {
                await MainActor.run {
                    dismiss()
                }
            }
            isCreating = false
        }
    }
}
