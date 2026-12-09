import SwiftUI

/// A simple, legible bird badge shared by the app icon, sidebar, and menu bar.
struct MockingbirdBrandMark: View {
    var size: CGFloat = 36

    private let navy = Color(red: 0.055, green: 0.13, blue: 0.20)
    private let cream = Color(red: 0.97, green: 0.93, blue: 0.83)

    var body: some View {
        ZStack {
            Circle().fill(navy)
            Circle()
                .strokeBorder(cream.opacity(0.82), lineWidth: max(0.8, size * 0.025))
                .padding(size * 0.085)
            Image(systemName: "bird.fill")
                .symbolRenderingMode(.monochrome)
                .font(.system(size: size * 0.53, weight: .regular))
                .foregroundStyle(cream)
                .offset(y: -size * 0.005)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Mockingbird")
    }
}
