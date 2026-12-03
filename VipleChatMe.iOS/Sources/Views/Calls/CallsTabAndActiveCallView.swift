import SwiftUI
import AVFoundation
#if canImport(ReplayKit)
import ReplayKit
#endif
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Onglet 3 : Historique d'Appels & Appel Audio/Vidéo Plein Écran (Propulsé en Coulisse par Viple Visio)

public struct CallsTabView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var onlyMissed: Bool = false
    @State private var showingNewCallPicker: Bool = false

    public init() {}

    private var displayedCalls: [ChatMeCallRecord] {
        if onlyMissed {
            return vm.calls.filter { !$0.isOutgoing && $0.status == "missed" }
        }
        return vm.calls
    }

    public var body: some View {
        ZStack {
            ChatMePalette.screenBackground(for: colorScheme)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Picker("Filtre", selection: $onlyMissed) {
                    Text("Tous").tag(false)
                    Text("Manqués").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                if displayedCalls.isEmpty {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "phone.badge.waveform.fill")
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: 44))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Text(onlyMissed ? "Aucun appel manqué" : "Aucun appel récent")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                        Text("Appelez vos amis en audio ou en vidéo directement depuis vos discussions ou ici.")
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                    Spacer()
                } else {
                    List {
                        ForEach(displayedCalls) { record in
                            callRow(record)
                                .listRowBackground(ChatMePalette.cardBackground(for: colorScheme))
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                    .refreshable {
                        await vm.reloadCalls()
                    }
                }
            }
        }
        .navigationTitle("Appels")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingNewCallPicker = true
                } label: {
                    Image(systemName: "phone.badge.plus")
                        .font(.system(size: 16, weight: .bold))
                }
            }
        }
        .sheet(isPresented: $showingNewCallPicker) {
            NewCallContactPickerSheet()
                .environmentObject(vm)
        }
    }

    private func callRow(_ record: ChatMeCallRecord) -> some View {
        let peer = record.peer ?? ChatMeUser(displayName: "Contact")
        let isMissed = !record.isOutgoing && record.status == "missed"

        return HStack(spacing: 12) {
            ChatMeAvatarView(
                name: peer.displayName,
                avatarUrl: peer.avatarUrl,
                colorHex: peer.avatarColor,
                size: 46,
                isOnline: peer.isOnline
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(peer.displayName)
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(isMissed ? ChatMePalette.dangerRed : ChatMePalette.primaryText(for: colorScheme))

                HStack(spacing: 5) {
                    Image(systemName: record.isOutgoing ? "phone.arrow.up.right.fill" : "phone.arrow.down.left.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(isMissed ? ChatMePalette.dangerRed : .secondary)
                    Text(callSubtitle(record))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text(ChatMeDateFormatter.shortRelativeTime(from: record.startedAtUtc))
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)

            Button {
                Task { await vm.startCall(with: peer, isVideo: record.isVideo) }
            } label: {
                Image(systemName: record.isVideo ? "video.fill" : "phone.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(ChatMePalette.electricBlue)
                    .padding(8)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 3)
    }

    private func callSubtitle(_ r: ChatMeCallRecord) -> String {
        let typeLabel = r.isVideo ? "Vidéo" : "Audio"
        switch r.status {
        case "missed": return "\(typeLabel) · Manqué"
        case "declined": return "\(typeLabel) · Refusé"
        case "ended":
            if r.durationSeconds > 0 {
                return "\(typeLabel) · \(ChatMeDateFormatter.durationLabel(seconds: Double(r.durationSeconds)))"
            }
            return "\(typeLabel) · Terminé"
        default:
            return typeLabel
        }
    }
}

private struct NewCallContactPickerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(vm.contacts) { contact in
                HStack(spacing: 12) {
                    ChatMeAvatarView(
                        name: contact.displayName,
                        avatarUrl: contact.avatarUrl,
                        colorHex: contact.avatarColor,
                        size: 44,
                        isOnline: contact.isOnline
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact.displayName).font(.headline)
                        Text("@\(contact.handle)").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()

                    Button {
                        dismiss()
                        Task { await vm.startCall(with: contact, isVideo: false) }
                    } label: {
                        Image(systemName: "phone.fill")
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(ChatMePalette.electricBlue))
                    }
                    .buttonStyle(.plain)

                    Button {
                        dismiss()
                        Task { await vm.startCall(with: contact, isVideo: true) }
                    } label: {
                        Image(systemName: "video.fill")
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(ChatMePalette.aquaMint))
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("Nouvel appel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Interface Native d'Appel (Connectée Invisiblement au Salon Privé Viple Visio)

public struct ActiveCallFullScreenView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @ObservedObject private var visioEngine = ChatMeVisioCallEngine.shared

    public let call: ChatMeCallRecord
    @State private var isSharingScreen: Bool = false

    public init(call: ChatMeCallRecord) {
        self.call = call
    }

    private var currentCall: ChatMeCallRecord {
        vm.activeCall ?? call
    }

    private var peer: ChatMeUser {
        currentCall.peer ?? currentCall.callee ?? currentCall.caller ?? ChatMeUser(displayName: "Contact")
    }

    private var isIncomingRinging: Bool {
        !currentCall.isOutgoing && currentCall.status == "ringing"
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(chatMeHex: "#050B18"),
                    Color(chatMeHex: "#0F224A"),
                    Color(chatMeHex: "#082C38")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            #if canImport(UIKit)
            if currentCall.isVideo {
                if let remoteImg = visioEngine.remoteVideoFrame {
                    Image(uiImage: remoteImg)
                        .resizable()
                        .scaledToFill()
                        .ignoresSafeArea()
                        .overlay(Color.black.opacity(0.12))
                } else if visioEngine.isCameraEnabled && currentCall.status != "connected" {
                    VisioLocalCameraPreviewRepresentable(session: visioEngine.cameraCaptureBox.session)
                        .ignoresSafeArea()
                        .overlay(Color.black.opacity(0.32))
                }
            }
            #endif

            VStack(spacing: 18) {
                HStack {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            vm.isActiveCallMinimizedPiP = true
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "pip.enter")
                                .font(.system(size: 13, weight: .bold))
                            Text("Réduire")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(0.18)))
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11))
                        Text(isSharingScreen ? "Partage d'écran actif" : "Appel chiffré")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.white.opacity(0.78))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.32)))

                    Spacer()

                    #if canImport(UIKit)
                    if currentCall.isVideo && visioEngine.isCameraEnabled && (visioEngine.remoteVideoFrame != nil || currentCall.status == "connected") {
                        VisioLocalCameraPreviewRepresentable(session: visioEngine.cameraCaptureBox.session)
                            .frame(width: 96, height: 136)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Color.white.opacity(0.35), lineWidth: 1.5)
                            )
                            .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    }
                    #endif
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)

                Spacer()

                #if canImport(UIKit)
                let hideCenterAvatar = currentCall.isVideo && visioEngine.remoteVideoFrame != nil
                #else
                let hideCenterAvatar = false
                #endif

                if !hideCenterAvatar {
                    VStack(spacing: 14) {
                        ChatMeAvatarView(
                            name: peer.displayName,
                            avatarUrl: peer.avatarUrl,
                            colorHex: peer.avatarColor,
                            size: 108,
                            isOnline: true
                        )
                        .shadow(color: .black.opacity(0.4), radius: 20, y: 8)

                        Text(peer.displayName)
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundStyle(.white)

                        Text(callStatusText)
                            .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(ChatMePalette.aquaMint)
                    }
                } else {
                    VStack(spacing: 4) {
                        Text(peer.displayName)
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(callStatusText)
                            .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(ChatMePalette.aquaMint)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.black.opacity(0.38)))
                }

                Spacer()

                if isIncomingRinging {
                    HStack(spacing: 56) {
                        Button {
                            Task { await vm.endOrDeclineActiveCall(decline: true) }
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: "phone.down.fill")
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 68, height: 68)
                                    .background(Circle().fill(ChatMePalette.dangerRed))
                                Text("Refuser")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                        }

                        Button {
                            Task {
                                await vm.answerIncomingCall()
                            }
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: currentCall.isVideo ? "video.fill" : "phone.fill")
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 68, height: 68)
                                    .background(Circle().fill(ChatMePalette.onlineGreen))
                                Text("Accepter")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .padding(.bottom, 42)
                } else {
                    HStack(spacing: 20) {
                        callControlCircle(
                            icon: visioEngine.isMuted ? "mic.slash.fill" : "mic.fill",
                            active: visioEngine.isMuted,
                            label: "Muet"
                        ) {
                            let nextMuted = !visioEngine.isMuted
                            visioEngine.updateMediaState(
                                muted: nextMuted,
                                videoEnabled: currentCall.isVideo && visioEngine.isCameraEnabled,
                                frontCamera: visioEngine.useFrontCamera
                            )
                            ChatMeHaptics.light()
                        }

                        callControlCircle(
                            icon: visioEngine.isSpeakerOn ? "speaker.wave.3.fill" : "speaker.fill",
                            active: visioEngine.isSpeakerOn,
                            label: "HP"
                        ) {
                            let nextSpeaker = !visioEngine.isSpeakerOn
                            visioEngine.setSpeaker(nextSpeaker)
                            if currentCall.isOutgoing && currentCall.status == "ringing" {
                                ChatMeCallTonePlayer.shared.playOutgoingRingback(speaker: nextSpeaker)
                            }
                            ChatMeHaptics.light()
                        }

                        callControlCircle(
                            icon: isSharingScreen ? "rectangle.inset.filled.and.person.filled" : "rectangle.on.rectangle.angled",
                            active: isSharingScreen,
                            label: "Écran"
                        ) {
                            #if canImport(ReplayKit)
                            let rec = RPScreenRecorder.shared()
                            if isSharingScreen {
                                rec.stopCapture { _ in }
                                isSharingScreen = false
                            } else if rec.isAvailable {
                                rec.startCapture(handler: { _, _, _ in }, completionHandler: { err in
                                    Task { @MainActor in
                                        isSharingScreen = (err == nil)
                                    }
                                })
                            }
                            #else
                            isSharingScreen.toggle()
                            #endif
                            ChatMeHaptics.light()
                        }

                        if currentCall.isVideo {
                            callControlCircle(
                                icon: visioEngine.isCameraEnabled ? "video.fill" : "video.slash.fill",
                                active: !visioEngine.isCameraEnabled,
                                label: "Caméra"
                            ) {
                                let nextCam = !visioEngine.isCameraEnabled
                                if currentCall.status == "connected" {
                                    visioEngine.updateMediaState(
                                        muted: visioEngine.isMuted,
                                        videoEnabled: nextCam,
                                        frontCamera: visioEngine.useFrontCamera
                                    )
                                } else {
                                    visioEngine.isCameraEnabled = nextCam
                                    if nextCam {
                                        visioEngine.startLocalCameraPreview(front: visioEngine.useFrontCamera)
                                    } else {
                                        visioEngine.stopLocalCameraPreview()
                                    }
                                }
                            }

                            callControlCircle(
                                icon: "arrow.triangle.2.circlepath.camera.fill",
                                active: false,
                                label: "Retourner"
                            ) {
                                let nextFront = !visioEngine.useFrontCamera
                                if currentCall.status == "connected" {
                                    visioEngine.updateMediaState(
                                        muted: visioEngine.isMuted,
                                        videoEnabled: visioEngine.isCameraEnabled,
                                        frontCamera: nextFront
                                    )
                                } else {
                                    visioEngine.useFrontCamera = nextFront
                                    if visioEngine.isCameraEnabled {
                                        visioEngine.startLocalCameraPreview(front: nextFront)
                                    }
                                }
                            }
                        }

                        Button {
                            Task { await vm.endOrDeclineActiveCall(decline: false) }
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: "phone.down.fill")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 58, height: 58)
                                    .background(Circle().fill(ChatMePalette.dangerRed))
                                Text("Raccrocher")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.9))
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 18)
                    .background(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(Color.black.opacity(0.42))
                    )
                    .padding(.bottom, 28)
                }
            }
        }
        .onAppear {
            if currentCall.status == "connected" {
                ChatMeCallTonePlayer.shared.stop()
                visioEngine.connectIfNeeded(for: currentCall)
            } else if currentCall.isOutgoing {
                visioEngine.prepareOutgoingSignaling(for: currentCall)
            } else if isIncomingRinging {
                if !ChatMeCallKitManager.shared.isCallKitHandlingRingtone(for: currentCall.id) {
                    ChatMeCallTonePlayer.shared.playIncomingRingtone()
                }
            }
        }
        .onChange(of: vm.activeCall?.status) { _, newStatus in
            if newStatus == "connected" {
                ChatMeCallTonePlayer.shared.stop()
                visioEngine.connectIfNeeded(for: currentCall)
            } else if newStatus == "ended" || newStatus == "declined" || newStatus == "missed" {
                ChatMeCallTonePlayer.shared.stop()
                visioEngine.disconnect()
            }
        }
        .onChange(of: vm.callKitMutedState) { _, systemMuted in
            if visioEngine.isMuted != systemMuted {
                visioEngine.updateMediaState(
                    muted: systemMuted,
                    videoEnabled: currentCall.isVideo && visioEngine.isCameraEnabled,
                    frontCamera: visioEngine.useFrontCamera
                )
            }
        }
        .onDisappear {
            // Ne jamais déconnecter l'audio lors d'un passage en PiP (« Réduire ») ou d'un verrouillage écran !
            if vm.activeCall == nil {
                ChatMeCallTonePlayer.shared.stop()
                visioEngine.disconnect()
            }
        }
    }

    private var callStatusText: String {
        if currentCall.status == "connected" {
            if visioEngine.peerAudioMuted {
                return "\(ChatMeDateFormatter.durationLabel(seconds: Double(vm.activeCallElapsedSeconds))) · Micro coupé"
            }
            return ChatMeDateFormatter.durationLabel(seconds: Double(vm.activeCallElapsedSeconds))
        }
        if isIncomingRinging {
            return currentCall.isVideo ? "Appel vidéo entrant…" : "Appel vocal entrant…"
        }
        return "Sonnerie en cours…"
    }

    private func callControlCircle(icon: String, active: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(active ? Color(chatMeHex: "#0B1528") : .white)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(active ? Color.white : Color.white.opacity(0.18)))
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }
}

#if canImport(UIKit)
public final class CallVideoPreviewUIView: UIView {
    public override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    public var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}

private struct VisioLocalCameraPreviewRepresentable: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> CallVideoPreviewUIView {
        let view = CallVideoPreviewUIView()
        view.backgroundColor = .black
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.session = session
        return view
    }

    func updateUIView(_ uiView: CallVideoPreviewUIView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
    }
}
#endif
