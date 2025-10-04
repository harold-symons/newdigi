import SwiftUI

struct ContactCard: View {
    let contact: Contact
    let isSelected: Bool
    let isSelectMode: Bool
    let palette: ColorPalette

    @Environment(\.colorScheme) private var colorScheme
    @State private var isDragging = false

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topTrailing) {
                // Avatar
                ZStack {
                    SwiftUI.Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.gray.opacity(0.2),
                                    Color.gray.opacity(0.1)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 72)

                    // Initials
                    Text(contact.name.prefix(1).uppercased())
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(palette.meta)
                }

                // Selection checkbox
                if isSelectMode {
                    ZStack {
                        SwiftUI.Circle()
                            .fill(isSelected ? Color.digiAccent : palette.field)
                            .frame(width: 24, height: 24)
                            .overlay(
                                SwiftUI.Circle()
                                    .stroke(isSelected ? Color.digiAccent : palette.outline, lineWidth: 2)
                            )

                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Color.white)
                        }
                    }
                    .offset(x: 4, y: -4)
                }
            }

            // Name
            Text(contact.name)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(palette.text.opacity(0.9))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(height: 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(palette.card)

                // Subtle texture
                RoundedRectangle(cornerRadius: 12)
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
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: colorScheme == .dark ? Color.black.opacity(0.6) : Color.black.opacity(0.08), radius: isDragging ? 16 : 8, x: 0, y: isDragging ? 8 : 4)
        .scaleEffect(isDragging ? 1.04 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDragging)
    }
}
