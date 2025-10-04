import SwiftUI

struct CirclesDock: View {
    @ObservedObject var viewModel: CirclesViewModel
    let palette: ColorPalette

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                // Create Circle bubble
                CreateCircleBubble(palette: palette)
                    .onTapGesture {
                        viewModel.showingCreateCircle = true
                    }

                // Circle bubbles
                ForEach(viewModel.circles) { circle in
                    CircleBubble(
                        circle: circle,
                        isDropTarget: viewModel.targetCircleID == circle.id,
                        palette: palette
                    )
                    .onTapGesture {
                        // TODO: Show circle detail
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .background(
            ZStack {
                // Top border shadow
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                palette.outline.opacity(0.8),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 5)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        )
        .frame(height: 100)
    }
}

// MARK: - Create Circle Bubble

struct CreateCircleBubble: View {
    let palette: ColorPalette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                SwiftUI.Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                palette.field,
                                palette.field.opacity(0.8)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 100, height: 100)

                SwiftUI.Circle()
                    .strokeBorder(
                        style: StrokeStyle(lineWidth: 2, dash: [8, 4])
                    )
                    .foregroundStyle(palette.outline)
                    .frame(width: 100, height: 100)

                Image(systemName: "plus")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(palette.meta)
            }
            .shadow(color: colorScheme == .dark ? Color.black.opacity(0.4) : Color.black.opacity(0.14), radius: 8, x: 0, y: 4)

            Text(LocalizedStrings.Circles.createCircle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.meta)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(width: 100)
        }
    }
}

// MARK: - Circle Bubble

struct CircleBubble: View {
    let circle: Circle
    let isDropTarget: Bool
    let palette: ColorPalette

    @Environment(\.colorScheme) private var colorScheme

    private var circleColor: Color {
        // Simple hash-based color assignment
        let colors: [Color] = [
            Color(red: 0.08, green: 0.72, blue: 0.65), // teal
            Color(red: 0.98, green: 0.45, blue: 0.09), // orange
            Color(red: 0.66, green: 0.33, blue: 0.97), // purple
            Color(red: 0.23, green: 0.51, blue: 0.96), // blue
            Color(red: 0.93, green: 0.28, blue: 0.60), // pink
            Color(red: 0.06, green: 0.73, blue: 0.51), // green
        ]
        let hash = abs(circle.id.hashValue)
        return colors[hash % colors.count]
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                // Main circle
                SwiftUI.Circle()
                    .fill(circleColor)
                    .frame(width: 100, height: 100)
                    .overlay(
                        // Embossed effect
                        SwiftUI.Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(colorScheme == .dark ? 0.15 : 0.25),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                    )
                    .overlay(
                        // Inner highlight
                        SwiftUI.Circle()
                            .stroke(Color.white.opacity(colorScheme == .dark ? 0.1 : 0.3), lineWidth: 1)
                            .blur(radius: 0.5)
                            .offset(y: -0.5)
                    )

                // Circle name
                Text(circle.name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .shadow(color: Color.black.opacity(0.3), radius: 2, x: 0, y: 1)
                    .lineLimit(1)
                    .padding(.horizontal, 8)

                // Drop target highlight
                if isDropTarget {
                    SwiftUI.Circle()
                        .stroke(Color.white, lineWidth: 3)
                        .frame(width: 106, height: 106)
                        .shadow(color: circleColor, radius: 8)
                }
            }
            .shadow(
                color: colorScheme == .dark ? Color.black.opacity(0.6) : Color.black.opacity(isDropTarget ? 0.24 : 0.14),
                radius: isDropTarget ? 16 : 8,
                x: 0,
                y: 4
            )
            .scaleEffect(isDropTarget ? 1.03 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDropTarget)

            // Member count
            Text(LocalizedStrings.Circles.memberCount(circle.memberCount))
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(palette.meta)
        }
    }
}
