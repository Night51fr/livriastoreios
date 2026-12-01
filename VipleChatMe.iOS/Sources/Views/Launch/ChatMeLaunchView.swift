import SwiftUI

// MARK: - Écran de Lancement Animé « Viple ChatMe » (`ChatMeLaunchView.swift` • Swift 6)

public struct ChatMeLaunchView: View {
    @State private var pulse: Bool = false

    public init() {}

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(chatMeHex: "#050B18"),
                    Color(chatMeHex: "#0C1E46"),
                    Color(chatMeHex: "#072B36")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(ChatMePalette.brandGradient.opacity(0.28))
                        .frame(width: 132, height: 132)
                        .scaleEffect(pulse ? 1.14 : 0.92)
                        .blur(radius: 14)

                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(ChatMePalette.brandGradient)
                        .frame(width: 92, height: 92)
                        .shadow(color: ChatMePalette.electricBlue.opacity(0.55), radius: 22, y: 10)
                        .overlay(
                            Image(systemName: "bubble.left.and.bubble.right.fill")
                                .font(.system(size: 40, weight: .bold))
                                .foregroundStyle(.white)
                        )
                }

                VStack(spacing: 6) {
                    Text("Viple ChatMe")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundStyle(.white)

                    Text(" propulsé par Viple Live ID")
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(ChatMePalette.aquaMint)
                }

                ProgressView()
                    .tint(.white)
                    .padding(.top, 8)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}
