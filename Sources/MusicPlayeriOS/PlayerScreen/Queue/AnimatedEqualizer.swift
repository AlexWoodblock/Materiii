import SwiftUI

struct AnimatedEqualizer: View {
    @State private var heights: [CGFloat] = [0.3, 0.5, 0.7, 0.4, 0.6, 0.8]

    var body: some View {
        HStack(spacing: 1.5) {
            ForEach(0..<heights.count, id: \.self) { index in
                Rectangle()
                    .frame(width: 2, height: 8 * heights[index])
                    .clipShape(.rect(cornerRadius: 1))
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.4).repeatForever(autoreverses: true).delay(0)) {
                heights[0] = 0.8
            }
            withAnimation(.easeInOut(duration: 0.3).repeatForever(autoreverses: true).delay(0.1)) {
                heights[1] = 0.3
            }
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true).delay(0.05)) {
                heights[2] = 1.0
            }
            withAnimation(.easeInOut(duration: 0.35).repeatForever(autoreverses: true).delay(0.2)) {
                heights[3] = 0.5
            }
            withAnimation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true).delay(0.15)) {
                heights[4] = 0.9
            }
            withAnimation(.easeInOut(duration: 0.4).repeatForever(autoreverses: true).delay(0.25)) {
                heights[5] = 0.4
            }
        }
    }
}