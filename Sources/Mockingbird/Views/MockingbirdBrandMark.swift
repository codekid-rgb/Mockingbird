import SwiftUI

/// A compact, vintage-inspired bird badge used throughout the app.
struct MockingbirdBrandMark: View {
    var size: CGFloat = 36

    private let navy = Color(red: 0.055, green: 0.13, blue: 0.20)
    private let cream = Color(red: 0.97, green: 0.93, blue: 0.83)
    private let sky = Color(red: 0.48, green: 0.69, blue: 0.76)
    private let branch = Color(red: 0.43, green: 0.27, blue: 0.16)
    private let leaf = Color(red: 0.34, green: 0.39, blue: 0.20)

    var body: some View {
        ZStack {
            Circle()
                .fill(navy)
            Circle()
                .stroke(cream, lineWidth: max(1, size * 0.035))
                .padding(size * 0.075)
            Circle()
                .fill(sky)
                .padding(size * 0.15)

            // Perched branch.
            Capsule()
                .fill(branch)
                .frame(width: size * 0.57, height: size * 0.055)
                .rotationEffect(.degrees(-9))
                .offset(x: size * 0.02, y: size * 0.19)

            Ellipse()
                .fill(leaf)
                .frame(width: size * 0.15, height: size * 0.075)
                .rotationEffect(.degrees(-35))
                .offset(x: size * 0.22, y: size * 0.12)

            Image(systemName: "bird.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(navy)
                .frame(width: size * 0.57, height: size * 0.49)
                .rotationEffect(.degrees(-7))
                .offset(x: -size * 0.015, y: -size * 0.015)

            Circle()
                .fill(cream)
                .frame(width: size * 0.045, height: size * 0.045)
                .offset(x: size * 0.125, y: -size * 0.105)
        }
        .frame(width: size, height: size)
        .overlay(Circle().stroke(navy.opacity(0.8), lineWidth: max(0.5, size * 0.018)))
        .accessibilityLabel("Mockingbird")
    }
}
