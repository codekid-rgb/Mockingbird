import SwiftUI

/// A restrained heritage bird mark: a clean perched songbird, without a microphone motif.
struct MockingbirdBrandMark: View {
    var size: CGFloat = 36

    private let navy = Color(red: 0.055, green: 0.13, blue: 0.20)
    private let cream = Color(red: 0.97, green: 0.93, blue: 0.83)
    private let sky = Color(red: 0.68, green: 0.79, blue: 0.78)
    private let branch = Color(red: 0.72, green: 0.57, blue: 0.36)

    var body: some View {
        ZStack {
            Circle().fill(navy)
            Circle().strokeBorder(cream.opacity(0.9), lineWidth: max(1, size * 0.025))
                .padding(size * 0.075)
            Circle().fill(sky).padding(size * 0.13)

            Capsule().fill(branch)
                .frame(width: size * 0.58, height: size * 0.035)
                .rotationEffect(.degrees(-5))
                .offset(x: size * 0.01, y: size * 0.205)

            BirdSilhouette().fill(navy)
                .frame(width: size * 0.67, height: size * 0.61)
                .offset(x: -size * 0.005, y: -size * 0.005)

            BirdWing().fill(cream.opacity(0.9))
                .frame(width: size * 0.25, height: size * 0.16)
                .offset(x: -size * 0.055, y: size * 0.075)

            Triangle().fill(branch)
                .frame(width: size * 0.105, height: size * 0.075)
                .rotationEffect(.degrees(90))
                .offset(x: size * 0.255, y: -size * 0.105)

            Circle().fill(cream)
                .frame(width: size * 0.035, height: size * 0.035)
                .offset(x: size * 0.145, y: -size * 0.145)
        }
        .frame(width: size, height: size)
        .overlay(Circle().stroke(navy.opacity(0.85), lineWidth: max(0.5, size * 0.016)))
        .accessibilityLabel("Mockingbird")
    }
}

private struct BirdSilhouette: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        path.move(to: p(0.12, 0.73))
        path.addCurve(to: p(0.37, 0.48), control1: p(0.12, 0.55), control2: p(0.18, 0.43))
        path.addCurve(to: p(0.49, 0.18), control1: p(0.42, 0.39), control2: p(0.43, 0.18))
        path.addCurve(to: p(0.72, 0.17), control1: p(0.56, 0.04), control2: p(0.69, 0.06))
        path.addCurve(to: p(0.76, 0.39), control1: p(0.81, 0.24), control2: p(0.82, 0.34))
        path.addCurve(to: p(0.91, 0.48), control1: p(0.84, 0.42), control2: p(0.89, 0.44))
        path.addLine(to: p(0.76, 0.54))
        path.addCurve(to: p(0.78, 0.76), control1: p(0.79, 0.61), control2: p(0.82, 0.7))
        path.addLine(to: p(0.98, 0.94))
        path.addLine(to: p(0.69, 0.85))
        path.addCurve(to: p(0.22, 0.86), control1: p(0.53, 0.91), control2: p(0.34, 0.91))
        path.addCurve(to: p(0.12, 0.73), control1: p(0.12, 0.83), control2: p(0.08, 0.78))
        path.closeSubpath()
        return path
    }
}

private struct BirdWing: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY * 0.58))
        path.addCurve(to: CGPoint(x: rect.maxX, y: rect.maxY * 0.42),
                      control1: CGPoint(x: rect.maxX * 0.38, y: rect.minY),
                      control2: CGPoint(x: rect.maxX * 0.82, y: rect.maxY * 0.08))
        path.addCurve(to: CGPoint(x: rect.minX, y: rect.maxY * 0.58),
                      control1: CGPoint(x: rect.maxX * 0.66, y: rect.maxY),
                      control2: CGPoint(x: rect.maxX * 0.18, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
