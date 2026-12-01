import SwiftUI
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Onglet 2 : Stories 24h & Actus (`StoriesAndNotesView.swift` • Swift 6)

public struct StoriesAndNotesView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var showingComposer: Bool = false
    @State private var activeStoryGroup: ChatMeStoryGroup? = nil

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        myStatusBannerCard

                        Text("Stories récentes (24h)")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            .padding(.horizontal, 16)

                        if vm.stories.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "sparkles.rectangle.stack.fill")
                                    .font(.system(size: 42))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                Text("Aucune Story active")
                                    .font(.system(size: 16.5, weight: .bold))
                                Text("Publiez une photo ou une carte colorée visible pendant 24 heures par vos contacts Viple ChatMe.")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(32)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                                ForEach(vm.stories) { group in
                                    storyCardTile(group)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                    .padding(.vertical, 14)
                }
                .refreshable {
                    await vm.reloadStories()
                }
            }
            .navigationTitle("Stories & Actus")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingComposer = true
                    } label: {
                        Label("Publier", systemImage: "plus.circle.fill")
                            .font(.system(size: 16, weight: .bold))
                    }
                }
            }
            .sheet(isPresented: $showingComposer) {
                StoryComposerSheet()
                    .environmentObject(vm)
            }
            .fullScreenCover(item: $activeStoryGroup) { group in
                StoryPlayerFullScreenView(storyGroup: group)
                    .environmentObject(vm)
            }
        }
    }

    private var myStatusBannerCard: some View {
        Button {
            showingComposer = true
        } label: {
            HStack(spacing: 14) {
                ZStack(alignment: .bottomTrailing) {
                    ChatMeAvatarView(
                        name: vm.me.displayName,
                        avatarUrl: vm.me.avatarUrl,
                        colorHex: vm.me.avatarColor,
                        size: 58
                    )
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(ChatMePalette.aquaMint)
                        .background(Circle().fill(Color.black))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Ajouter à ma Story 24h")
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    Text("Photo instantanée ou texte sur fond dégradé")
                        .font(.system(size: 13))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                }
                Spacer()
                Image(systemName: "camera.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(ChatMePalette.electricBlue)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(ChatMePalette.cardBackground(for: colorScheme))
            )
            .padding(.horizontal, 16)
        }
        .buttonStyle(.plain)
    }

    private func storyCardTile(_ group: ChatMeStoryGroup) -> some View {
        let lastItem = group.items.last
        let preset = ChatMeThemePreset.resolve(lastItem?.backgroundGradient ?? "viple_cobalt")

        return Button {
            activeStoryGroup = group
        } label: {
            ZStack(alignment: .bottomLeading) {
                if let item = lastItem, item.kind == "image",
                   let url = ChatMeAPIClient.shared.resolveMediaURL(item.mediaUrl) {
                    AsyncImage(url: url) { phase in
                        if case .success(let img) = phase {
                            img.resizable().scaledToFill()
                        } else {
                            preset.bubbleGradient
                        }
                    }
                    .frame(height: 215)
                    .clipped()
                } else {
                    preset.bubbleGradient
                        .frame(height: 215)
                        .overlay(
                            Text(lastItem?.caption ?? "")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                                .lineLimit(4)
                                .padding(14)
                        )
                }

                LinearGradient(
                    colors: [.clear, .black.opacity(0.72)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 6) {
                    ChatMeAvatarView(
                        name: group.author.displayName,
                        avatarUrl: group.author.avatarUrl,
                        colorHex: group.author.avatarColor,
                        size: 36,
                        isOnline: group.author.isOnline,
                        hasUnseenStory: group.hasUnseen
                    )
                    Text(group.author.displayName)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                .padding(12)
            }
            .frame(height: 215)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Lecteur Plein Écran de Story 24h (Réactions & Réponse Directe)

public struct StoryPlayerFullScreenView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let storyGroup: ChatMeStoryGroup
    @State private var currentIndex: Int = 0
    @State private var replyText: String = ""

    private let quickReactions = ["🔥", "❤️", "😂", "👏", "😍", "💯"]

    public init(storyGroup: ChatMeStoryGroup) {
        self.storyGroup = storyGroup
    }

    private var currentItem: ChatMeStoryItem? {
        guard storyGroup.items.indices.contains(currentIndex) else { return storyGroup.items.first }
        return storyGroup.items[currentIndex]
    }

    public var body: some View {
        let preset = ChatMeThemePreset.resolve(currentItem?.backgroundGradient ?? "viple_cobalt")

        ZStack {
            preset.bubbleGradient.ignoresSafeArea()

            if let item = currentItem, item.kind == "image",
               let url = ChatMeAPIClient.shared.resolveMediaURL(item.mediaUrl) {
                AsyncImage(url: url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFit()
                    } else {
                        ProgressView().tint(.white)
                    }
                }
            } else if let item = currentItem {
                Text(item.caption)
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(32)
            }

            VStack {
                // Barres de progression
                HStack(spacing: 5) {
                    ForEach(storyGroup.items.indices, id: \.self) { idx in
                        Capsule()
                            .fill(idx <= currentIndex ? Color.white : Color.white.opacity(0.35))
                            .frame(height: 3)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                // En-tête auteur
                HStack(spacing: 10) {
                    ChatMeAvatarView(
                        name: storyGroup.author.displayName,
                        avatarUrl: storyGroup.author.avatarUrl,
                        colorHex: storyGroup.author.avatarColor,
                        size: 38
                    )
                    VStack(alignment: .leading, spacing: 1) {
                        Text(storyGroup.author.displayName)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                        if let item = currentItem {
                            Text("\(ChatMeDateFormatter.shortRelativeTime(from: item.createdAtUtc)) · 👁 \(item.viewCount)")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                    }
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)

                Spacer()

                if let item = currentItem, item.kind == "image", !item.caption.isEmpty {
                    Text(item.caption)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.black.opacity(0.5)))
                        .padding(.bottom, 8)
                }

                // Navigation Gauche / Droite
                HStack {
                    Button("← Précédente") {
                        if currentIndex > 0 { currentIndex -= 1 }
                    }
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.white.opacity(currentIndex > 0 ? 0.9 : 0.35))
                    .disabled(currentIndex == 0)

                    Spacer()

                    Button(currentIndex + 1 < storyGroup.items.count ? "Suivante →" : "Fermer") {
                        if currentIndex + 1 < storyGroup.items.count {
                            currentIndex += 1
                        } else {
                            dismiss()
                        }
                    }
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.white)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)

                if storyGroup.author.id != vm.me.id, let item = currentItem {
                    VStack(spacing: 10) {
                        HStack(spacing: 14) {
                            ForEach(quickReactions, id: \.self) { emoji in
                                Button {
                                    ChatMeHaptics.medium()
                                    Task {
                                        await vm.markStoryViewed(storyId: item.id, reactionEmoji: emoji)
                                        vm.showToast("Réaction \(emoji) envoyée")
                                    }
                                } label: {
                                    Text(emoji).font(.system(size: 26))
                                }
                            }
                        }

                        HStack(spacing: 10) {
                            TextField("Répondre à \(storyGroup.author.firstName)…", text: $replyText)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(Color.white.opacity(0.2)))
                                .foregroundStyle(.white)

                            if !replyText.trimmingCharacters(in: .whitespaces).isEmpty {
                                Button {
                                    let txt = replyText
                                    replyText = ""
                                    Task {
                                        await vm.markStoryViewed(storyId: item.id, replyText: txt)
                                        dismiss()
                                    }
                                } label: {
                                    Image(systemName: "paperplane.fill")
                                        .foregroundStyle(.white)
                                        .padding(10)
                                        .background(Circle().fill(ChatMePalette.electricBlue))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
        }
        .task(id: currentIndex) {
            if let item = currentItem {
                await vm.markStoryViewed(storyId: item.id)
            }
        }
    }
}

// MARK: - Compositeur de Story 24h (Texte Dégradé ou Photo)

public struct StoryComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var caption: String = ""
    @State private var selectedThemeId: String = "viple_cobalt"
    @State private var pickedPhoto: PhotosPickerItem? = nil
    @State private var pickedImageData: Data? = nil

    public init() {}

    public var body: some View {
        let preset = ChatMeThemePreset.resolve(selectedThemeId)

        NavigationStack {
            VStack(spacing: 18) {
                ZStack {
                    preset.bubbleGradient
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))

                    if let data = pickedImageData,
                       let uiImg = UIImage(data: data) {
                        Image(uiImage: uiImg)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 300)
                            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    }

                    TextField("Écrivez votre Story 24h…", text: $caption, axis: .vertical)
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(24)
                }
                .frame(height: 300)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(vm.themes) { th in
                            Button {
                                selectedThemeId = th.id
                            } label: {
                                Circle()
                                    .fill(th.bubbleGradient)
                                    .frame(width: 38, height: 38)
                                    .overlay(Circle().stroke(Color.primary, lineWidth: selectedThemeId == th.id ? 2.5 : 0))
                            }
                        }
                    }
                }

                PhotosPicker(selection: $pickedPhoto, matching: .images) {
                    Label(pickedImageData == nil ? "Choisir une photo" : "Changer la photo", systemImage: "photo.fill")
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color(UIColor.secondarySystemBackground)))
                }
                .onChange(of: pickedPhoto) { _, item in
                    guard let item else { return }
                    Task {
                        pickedImageData = try? await item.loadTransferable(type: Data.self)
                    }
                }

                Spacer()
            }
            .padding(20)
            .navigationTitle("Nouvelle Story 24h")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Publier") {
                        Task {
                            if let data = pickedImageData {
                                await vm.publishPhotoStory(imageData: data, caption: caption)
                            } else {
                                await vm.publishTextStory(caption: caption, gradientId: selectedThemeId)
                            }
                            dismiss()
                        }
                    }
                    .fontWeight(.bold)
                    .disabled(pickedImageData == nil && caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
