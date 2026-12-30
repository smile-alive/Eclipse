import SwiftUI

/// 代表「照片」的小图：傍晚的天空、太阳和两座山，外面一圈白边，像访达里的照片缩略图。
struct LandscapeThumbnail: View {
    var body: some View {
        Canvas { context, size in
            let sky = Gradient(colors: [.indigo, .pink, .orange])
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            context.fill(
                Path(ellipseIn: CGRect(x: size.width * 0.58, y: size.height * 0.28, width: 14, height: 14)),
                with: .color(.white.opacity(0.9)))
            context.fill(
                mountain(in: size, peak: 0.3, top: 0.45, spread: 0.5), with: .color(.indigo.mix(with: .black, by: 0.3)))
            context.fill(
                mountain(in: size, peak: 0.75, top: 0.6, spread: 0.45),
                with: .color(.indigo.mix(with: .black, by: 0.55)))
        }
        .frame(width: 84, height: 54)
        .clipShape(.rect(cornerRadius: 4))
        .padding(3)
        .background(.white, in: .rect(cornerRadius: 6))
        .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
    }

    private func mountain(in size: CGSize, peak: Double, top: Double, spread: Double) -> Path {
        Path { path in
            path.move(to: CGPoint(x: size.width * peak, y: size.height * top))
            path.addLine(to: CGPoint(x: size.width * (peak + spread), y: size.height))
            path.addLine(to: CGPoint(x: size.width * (peak - spread), y: size.height))
        }
    }
}
