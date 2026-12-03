import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Salons Vocaux Persistants & Communautés sur Invitation (`2026.12.5 IntuitivUpdate` • Arbre Générique Plat)

public struct ChatMeActiveCommunityVoiceBar: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @ObservedObject private var visio = ChatMeVisioCallEngine.shared
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        if let active = vm.activeCommunityVoiceChannel {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(ChatMePalette.onlineGreen.opacity(0.22))
                        .frame(width: 38, height: 38)
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .black))
                        .foregroundStyle(ChatMePalette.onlineGreen)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(active.iconEmoji) \(active.name)")
                        .font(.system(size: 13.5, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        .lineLimit(1)
                    Text("Connecté au salon vocal · Audio temps réel")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ChatMePalette.onlineGreen)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    visio.updateMediaState(muted: !visio.isMuted, videoEnabled: false, frontCamera: true)
                    ChatMeHaptics.light()
                } label: {
                    Image(systemName: visio.isMuted ? "mic.slash.fill" : "mic.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(visio.isMuted ? .white : ChatMePalette.primaryText(for: colorScheme))
                        .frame(width: 34, height: 34)
                        .background(
                            Circle().fill(visio.isMuted ? ChatMePalette.dangerRed : ChatMePalette.subtleFill(for: colorScheme))
                        )
                }
                .buttonStyle(.plain)

                Button {
                    visio.setSpeaker(!visio.isSpeakerOn)
                    ChatMeHaptics.light()
                } label: {
                    Image(systemName: visio.isSpeakerOn ? "speaker.wave.3.fill" : "speaker.wave.1.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(visio.isSpeakerOn ? .white : ChatMePalette.primaryText(for: colorScheme))
                        .frame(width: 34, height: 34)
                        .background(
                            Circle().fill(visio.isSpeakerOn ? ChatMePalette.electricBlue : ChatMePalette.subtleFill(for: colorScheme))
                        )
                }
                .buttonStyle(.plain)

                Button {
                    Task { await vm.leaveActiveCommunityVoiceChannel() }
                } label: {
                    Image(systemName: "phone.down.fill")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 34)
                        .background(Capsule().fill(ChatMePalette.dangerRed))
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(ChatMePalette.cardBackground(for: colorScheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(ChatMePalette.onlineGreen.opacity(0.45), lineWidth: 1.3)
                    )
            )
        }
    }
}

public struct ChatMeCommunityInviteCodeBanner: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    public let community: ChatMeCommunity
    @State private var copied: Bool = false

    public init(community: ChatMeCommunity) {
        self.community = community
    }

    public var body: some View {
        if community.isPrivate {
            HStack(spacing: 10) {
                Image(systemName: "key.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(ChatMePalette.starAmber)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Communauté sur invitation")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.86))
                    if !community.inviteCode.isEmpty {
                        Text("Code d'accès : \(community.inviteCode)")
                            .font(.system(size: 13.5, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                    } else {
                        Text("Accès réservé aux membres invités")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }

                Spacer()

                if !community.inviteCode.isEmpty {
                    Button {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = community.inviteCode
                        #endif
                        copied = true
                        ChatMeHaptics.success()
                        vm.showToast("Code \(community.inviteCode) copié")
                        Task {
                            try? await Task.sleep(nanoseconds: 2_000_000_000)
                            copied = false
                        }
                    } label: {
                        Label(copied ? "Copié ✓" : "Copier", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(ChatMePalette.starAmber))
                    }
                    .buttonStyle(.plain)
                }

                if community.isModerator {
                    Button {
                        Task { _ = await vm.regenerateCommunityInviteCode(communityId: community.id) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Color.white.opacity(0.2)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.black.opacity(0.26))
            )
        }
    }
}

public struct ChatMeCommunityVoiceChannelsSection: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    public let community: ChatMeCommunity
    public let compactPreview: Bool
    public let onCreateChannel: () -> Void

    public init(
        community: ChatMeCommunity,
        compactPreview: Bool = false,
        onCreateChannel: @escaping () -> Void
    ) {
        self.community = community
        self.compactPreview = compactPreview
        self.onCreateChannel = onCreateChannel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChatMeActiveCommunityVoiceBar()

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Salons vocaux publics", systemImage: "speaker.wave.2.bubble.left.fill")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                    Spacer()

                    Button(action: onCreateChannel) {
                        Label("Créer un salon", systemImage: "plus")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(ChatMePalette.electricBlue))
                    }
                    .buttonStyle(.plain)
                }

                if community.voiceChannels.isEmpty {
                    HStack(spacing: 10) {
                        Image(systemName: "waveform.badge.plus")
                            .font(.system(size: 20))
                            .foregroundStyle(ChatMePalette.aquaMint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Aucun salon vocal pour l'instant")
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            Text("Créez un salon vocal permanent : il restera ouvert même lorsqu'il est vide.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(ChatMePalette.subtleFill(for: colorScheme))
                    )
                } else {
                    let displayed = compactPreview ? Array(community.voiceChannels.prefix(3)) : community.voiceChannels
                    ForEach(displayed) { channel in
                        ChatMeCommunityVoiceChannelRow(community: community, channel: channel)
                    }
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(ChatMePalette.cardBackground(for: colorScheme))
            )
        }
        .padding(.horizontal, 14)
    }
}

private struct ChatMeCommunityVoiceChannelRow: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let community: ChatMeCommunity
    let channel: ChatMeCommunityVoiceChannel

    private var isConnectedHere: Bool {
        vm.activeCommunityVoiceChannel?.id == channel.id
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(channel.iconEmoji)
                    .font(.system(size: 20))
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isConnectedHere ? ChatMePalette.onlineGreen.opacity(0.20) : ChatMePalette.subtleFill(for: colorScheme))
                    )

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(channel.name)
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                        if channel.participantsCount > 0 {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(ChatMePalette.onlineGreen)
                                    .frame(width: 6, height: 6)
                                Text("\(channel.participantsCount) en vocal")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(ChatMePalette.onlineGreen)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(ChatMePalette.onlineGreen.opacity(0.14)))
                        }
                    }

                    if !channel.topic.isEmpty {
                        Text(channel.topic)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else if channel.participantsCount == 0 {
                        Text("Salon ouvert · Aucun membre connecté")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Button {
                    Task {
                        if isConnectedHere {
                            await vm.leaveActiveCommunityVoiceChannel()
                        } else {
                            await vm.joinCommunityVoiceChannel(communityId: community.id, channel: channel)
                        }
                    }
                } label: {
                    Text(isConnectedHere ? "Quitter" : "Rejoindre")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            Capsule().fill(isConnectedHere ? ChatMePalette.dangerRed : ChatMePalette.onlineGreen)
                        )
                }
                .buttonStyle(.plain)
            }

            if !channel.participants.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(channel.participants) { member in
                            HStack(spacing: 5) {
                                ChatMeAvatarView(
                                    name: member.displayName,
                                    avatarUrl: member.avatarUrl,
                                    colorHex: member.avatarColor,
                                    size: 20,
                                    isOnline: true
                                )
                                Text(member.displayName)
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(ChatMePalette.cardBackground(for: colorScheme)))
                        }
                    }
                }
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(ChatMePalette.subtleFill(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(isConnectedHere ? ChatMePalette.onlineGreen.opacity(0.55) : Color.clear, lineWidth: 1.2)
                )
        )
        .contextMenu {
            if community.isModerator || channel.createdById == vm.me.id {
                Button(role: .destructive) {
                    Task { await vm.deleteCommunityVoiceChannel(communityId: community.id, channelId: channel.id) }
                } label: {
                    Label("Supprimer ce salon vocal", systemImage: "trash.fill")
                }
            }
        }
    }
}

public struct ChatMeCreateVoiceChannelSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let community: ChatMeCommunity
    @State private var name: String = ""
    @State private var topic: String = ""
    @State private var emoji: String = "🔊"
    @State private var isCreating: Bool = false

    private let emojis = ["🔊", "🎙️", "🎮", "☕", "🎵", "📚", "🚀", "💬"]

    public init(community: ChatMeCommunity) {
        self.community = community
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Nouveau salon vocal dans \(community.prefixedSlug)") {
                    TextField("Nom du salon (ex : Général Vocal, Café du soir…)", text: $name)
                    TextField("Sujet ou ambiance (optionnel)", text: $topic)
                }

                Section("Icône du salon") {
                    Picker("Icône", selection: $emoji) {
                        ForEach(emojis, id: \.self) { e in
                            Text(e).tag(e)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Label("Ce salon vocal restera visible et accessible même lorsqu'il est vide, afin que n'importe quel membre puisse le rejoindre à tout moment.", systemImage: "info.circle.fill")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Créer un salon vocal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        isCreating = true
                        Task {
                            let created = await vm.createCommunityVoiceChannel(
                                communityId: community.id,
                                name: name,
                                topic: topic,
                                iconEmoji: emoji
                            )
                            isCreating = false
                            if created != nil {
                                dismiss()
                            }
                        }
                    } label: {
                        if isCreating {
                            ProgressView()
                        } else {
                            Text("Créer").fontWeight(.bold)
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 || isCreating)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

public struct ChatMeJoinCommunityByCodeSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public var onJoined: ((ChatMeCommunity) -> Void)? = nil
    @State private var code: String = ""
    @State private var isJoining: Bool = false

    public init(onJoined: ((ChatMeCommunity) -> Void)? = nil) {
        self.onJoined = onJoined
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "key.fill")
                            .foregroundStyle(ChatMePalette.electricBlue)
                        TextField("Ex : CM-7K9P2X", text: $code)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled(true)
                            .font(.system(size: 16, weight: .bold, design: .monospaced))

                        #if canImport(UIKit)
                        Button("Coller") {
                            if let clip = UIPasteboard.general.string {
                                code = clip.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                            }
                        }
                        .font(.system(size: 12.5, weight: .bold))
                        #endif
                    }
                } header: {
                    Text("Code d'invitation")
                } footer: {
                    Text("Saisissez le code fourni par un membre ou un administrateur pour débloquer la communauté privée, ses publications et ses salons vocaux.")
                }
            }
            .navigationTitle("Communauté sur invitation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        isJoining = true
                        Task {
                            let joined = await vm.joinCommunityByInviteCode(code)
                            isJoining = false
                            if let joined {
                                dismiss()
                                onJoined?(joined)
                            }
                        }
                    } label: {
                        if isJoining {
                            ProgressView()
                        } else {
                            Text("Rejoindre").fontWeight(.bold)
                        }
                    }
                    .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).count < 4 || isJoining)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
