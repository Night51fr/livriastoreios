import SwiftUI
import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Onglet 3 : Historique d'Appels & Appel Audio/Vidéo Plein Écran (`CallsTabAndActiveCallView.swift` • Swift 6)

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
        NavigationStack {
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
                            Text("Passez des appels vocaux et vidéo HD gratuits avec vos contacts Viple ChatMe.")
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
    }

    private func callRow(_ record: ChatMeCallRecord) -> some View {
        let peer = record.peer ?? ChatMeUser(displayName: "Contact Viple")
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

// MARK: - Interface Plein Écran d'Appel Audio & Vidéo (Caméra Native Strict Swift 6)

public struct ActiveCallFullScreenView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    public let call: ChatMeCallRecord
    @State private var isMuted: Bool = false
    @State private var isSpeakerOn: Bool = true
    @State private var isCameraEnabled: Bool = true
    @State private var useFrontCamera: Bool = true

    public init(call: ChatMeCallRecord) {
        self.call = call
    }

    private var peer: ChatMeUser {
        call.peer ?? call.callee ?? call.caller ?? ChatMeUser(displayName: "Contact Viple")
    }

    private var isIncomingRinging: Bool {
        !call.isOutgoing && call.status == "ringing"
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
            if call.isVideo && isCameraEnabled {
                CallCameraPreviewRepresentable(useFrontCamera: useFrontCamera)
                    .ignoresSafeArea()
                    .overlay(Color.black.opacity(0.28))
            }
            #endif

            VStack(spacing: 18) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11))
                        Text("Viple ChatMe · Appel sécurisé")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.white.opacity(0.78))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.32)))
                }
                .padding(.top, 14)

                Spacer()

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
                            configureCallAudioSession(speaker: call.isVideo)
                            Task { await vm.answerIncomingCall() }
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: call.isVideo ? "video.fill" : "phone.fill")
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
                            icon: isMuted ? "mic.slash.fill" : "mic.fill",
                            active: isMuted,
                            label: "Muet"
                        ) {
                            isMuted.toggle()
                            ChatMeHaptics.light()
                        }

                        callControlCircle(
                            icon: isSpeakerOn ? "speaker.wave.3.fill" : "speaker.fill",
                            active: isSpeakerOn,
                            label: "HP"
                        ) {
                            isSpeakerOn.toggle()
                            configureCallAudioSession(speaker: isSpeakerOn)
                        }

                        if call.isVideo {
                            callControlCircle(
                                icon: isCameraEnabled ? "video.fill" : "video.slash.fill",
                                active: !isCameraEnabled,
                                label: "Caméra"
                            ) {
                                isCameraEnabled.toggle()
                            }

                            callControlCircle(
                                icon: "arrow.triangle.2.circlepath.camera.fill",
                                active: false,
                                label: "Retourner"
                            ) {
                                useFrontCamera.toggle()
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
            isSpeakerOn = call.isVideo
            configureCallAudioSession(speaker: isSpeakerOn)
        }
    }

    private var callStatusText: String {
        if call.status == "connected" {
            return ChatMeDateFormatter.durationLabel(seconds: Double(vm.activeCallElapsedSeconds))
        }
        if isIncomingRinging {
            return call.isVideo ? "Appel vidéo Viple ChatMe entrant…" : "Appel audio Viple ChatMe entrant…"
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

    private func configureCallAudioSession(speaker: Bool) {
        let session = AVAudioSession.sharedInstance()
        var options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP]
        if speaker { options.insert(.defaultToSpeaker) }
        try? session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
        try? session.setActive(true)
    }
}

// MARK: - Aperçu Caméra Appel Vidéo Strictement Conforme Swift 6

#if canImport(UIKit)
public final class CallVideoPreviewUIView: UIView {
    public override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    public var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}

private final class CallCameraSessionBox: @unchecked Sendable {
    let session = AVCaptureSession()
    let queue = DispatchQueue(label: "com.viplenetwork.chatme.callcamera")
    private var currentFront: Bool? = nil

    func configure(front: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            if self.currentFront == front && self.session.isRunning { return }
            self.currentFront = front

            self.session.beginConfiguration()
            self.session.sessionPreset = .high
            for inp in self.session.inputs {
                self.session.removeInput(inp)
            }
            let pos: AVCaptureDevice.Position = front ? .front : .back
            if let dev = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: pos),
               let input = try? AVCaptureDeviceInput(device: dev),
               self.session.canAddInput(input) {
                self.session.addInput(input)
            }
            self.session.commitConfiguration()
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }
}

private struct CallCameraPreviewRepresentable: UIViewRepresentable {
    var useFrontCamera: Bool

    final class Coordinator {
        let box = CallCameraSessionBox()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> CallVideoPreviewUIView {
        let view = CallVideoPreviewUIView()
        view.backgroundColor = .black
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.session = context.coordinator.box.session
        context.coordinator.box.configure(front: useFrontCamera)
        return view
    }

    func updateUIView(_ uiView: CallVideoPreviewUIView, context: Context) {
        context.coordinator.box.configure(front: useFrontCamera)
    }

    static func dismantleUIView(_ uiView: CallVideoPreviewUIView, coordinator: Coordinator) {
        coordinator.box.stop()
    }
}
#endif
