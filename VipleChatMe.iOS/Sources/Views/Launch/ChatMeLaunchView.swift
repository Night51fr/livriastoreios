import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Acte 2 : Écran de Lancement Animé « Viple ChatMe » (Émerge du Portail Cenelis Apps • Swift 6)

public struct ChatMeLaunchView: View {
    @State private var pulse: Bool = false
    @State private var emblemAppeared: Bool = false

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
                        .frame(width: 136, height: 136)
                        .scaleEffect(emblemAppeared ? (pulse ? 1.14 : 0.96) : 1.35)
                        .blur(radius: 14)

                    Group {
                        #if canImport(UIKit)
                        if let iconImg = UIImage(named: "EcoIconVipleChatMe") {
                            Image(uiImage: iconImg)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFill()
                                .frame(width: 98, height: 98)
                                .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 23, style: .continuous)
                                        .stroke(Color.white.opacity(0.38), lineWidth: 1.2)
                                )
                                .shadow(color: ChatMePalette.electricBlue.opacity(0.50), radius: 22, y: 10)
                        } else {
                            fallbackIcon
                        }
                        #else
                        fallbackIcon
                        #endif
                    }
                    .scaleEffect(emblemAppeared ? 1.0 : 1.18)
                }

                VStack(spacing: 6) {
                    Text("Viple ChatMe")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Propulsé par Viple ID")
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(ChatMePalette.aquaMint)
                }
                .opacity(emblemAppeared ? 1.0 : 0.0)
                .offset(y: emblemAppeared ? 0 : 10)

                ProgressView()
                    .tint(.white)
                    .padding(.top, 8)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.54, dampingFraction: 0.78)) {
                emblemAppeared = true
            }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private var fallbackIcon: some View {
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
}
