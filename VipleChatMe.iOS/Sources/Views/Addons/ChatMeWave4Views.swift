import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Vues Complémentaires Wave 4 : Codes OTP (.mrte + BIMI + 10 min + Restauration), Rappels de Messages & Suivis Viple Delivery (`ChatMeWave4Views.swift` • Swift 6)

// MARK: - 1. Modale Premier Lancement : « Souhaitez-vous recevoir vos codes ici ? »

public struct FirstLaunchOtpRoutingPromptSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var isSaving: Bool = false

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [ChatMePalette.electricBlue.opacity(0.22), ChatMePalette.aquaMint.opacity(0.22)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 92, height: 92)

                        Image(systemName: "key.radiowaves.forward.fill")
                            .font(.system(size: 38, weight: .bold))
                            .foregroundStyle(ChatMePalette.brandGradient)
                    }
                    .padding(.top, 12)

                    VStack(spacing: 8) {
                        Text("Souhaitez-vous recevoir vos codes ici ?")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                        Text("Recevez automatiquement vos codes de vérification reçus sur votre adresse Viple Mail directement dans Viple ChatMe.")
                            .font(.system(size: 14.5))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            .padding(.horizontal, 10)
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        featureBullet(
                            icon: "lock.shield.fill",
                            tint: ChatMePalette.aquaMint,
                            title: "Chiffrés en .mrte & boîte Viple Mail allégée",
                            subtitle: "Le mail de code n'apparaît plus dans Viple Mail et vous est remis instantanément dans un conteneur Cenelis MailRTE (.mrte)."
                        )

                        featureBullet(
                            icon: "checkmark.seal.fill",
                            tint: ChatMePalette.electricBlue,
                            title: "Entreprise vérifiée & logo BIMI",
                            subtitle: "Chaque expéditeur dispose d'une conversation dédiée en lecture seule avec son logo BIMI et son badge certifié."
                        )

                        featureBullet(
                            icon: "timer",
                            tint: ChatMePalette.starAmber,
                            title: "Effacement automatique après 10 minutes",
                            subtitle: "Pour votre sécurité, les messages contenant un code à usage unique disparaissent d'eux-mêmes au bout de 10 minutes."
                        )

                        featureBullet(
                            icon: "arrow.uturn.backward.circle.fill",
                            tint: ChatMePalette.violetPulse,
                            title: "Restauration en 1 toucher en cas d'erreur",
                            subtitle: "Si un mail ordinaire était détecté à tort comme code OTP, vous pouvez le renvoyer immédiatement dans Viple Mail."
                        )
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(ChatMePalette.cardBackground(for: colorScheme))
                    )

                    VStack(spacing: 11) {
                        Button {
                            guard !isSaving else { return }
                            isSaving = true
                            Task {
                                await vm.setOtpRoutingDecision(enabled: true)
                                isSaving = false
                                dismiss()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isSaving {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "checkmark.shield.fill")
                                }
                                Text("Oui, recevoir mes codes dans ChatMe")
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(ChatMePalette.brandGradient)
                            )
                            .foregroundStyle(.white)
                        }
                        .disabled(isSaving)

                        Button {
                            guard !isSaving else { return }
                            isSaving = true
                            Task {
                                await vm.setOtpRoutingDecision(enabled: false)
                                isSaving = false
                                dismiss()
                            }
                        } label: {
                            Text("Non, les laisser dans Viple Mail")
                                .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(ChatMePalette.subtleFill(for: colorScheme))
                                )
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        }
                        .disabled(isSaving)

                        Text("Vous pourrez modifier ce choix à tout moment dans Réglages > Ajouts de fonctions.")
                            .font(.system(size: 11.5))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(ChatMePalette.screenBackground(for: colorScheme).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func featureBullet(icon: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tint.opacity(0.14)))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                Text(subtitle)
                    .font(.system(size: 12.5))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - 2. Réglages > Ajouts de fonctions > Codes de vérification (OTP) & Restauration des faux positifs

public struct ChatMeOtpAddonDetailView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @State private var restoringId: String? = nil

    public init() {}

    private var isOtpEnabled: Bool {
        vm.otpRoutingDecision == "enabled"
    }

    public var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(ChatMePalette.electricBlue.opacity(0.16))
                            .frame(width: 50, height: 50)
                        Image(systemName: "key.radiowaves.forward.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Codes de vérification (OTP)")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                        Text(isOtpEnabled
                             ? "Actif · Réception chiffrée .mrte dans ChatMe"
                             : "Désactivé · Les codes restent dans Viple Mail")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(isOtpEnabled ? ChatMePalette.onlineGreen : .secondary)
                    }
                }
                .padding(.vertical, 4)

                Toggle(
                    isOn: Binding(
                        get: { isOtpEnabled },
                        set: { newVal in
                            Task { await vm.setOtpRoutingDecision(enabled: newVal) }
                        }
                    )
                ) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Recevoir mes codes ici")
                            .font(.system(size: 15.5, weight: .bold))
                        Text("Masque le mail OTP dans Viple Mail et livre le code dans une conversation vérifiée en lecture seule.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                .tint(ChatMePalette.electricBlue)
            } footer: {
                Text("Chaque code OTP est scellé dans un conteneur Cenelis MailRTE (.mrte), accompagné du logo BIMI et du badge certifié de l'expéditeur, puis s'efface automatiquement après 10 minutes.")
            }

            Section {
                if vm.otpInterceptedMails.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "tray.and.arrow.down")
                            .font(.system(size: 26))
                            .foregroundStyle(.secondary)
                        Text("Aucun mail intercepté récemment")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Si un e-mail est acheminé vers ChatMe comme code OTP, il apparaîtra ici afin que vous puissiez le restaurer dans Viple Mail s'il a été détecté à tort.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                } else {
                    ForEach(vm.otpInterceptedMails) { item in
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 10) {
                                ChatMeAvatarView(
                                    name: item.senderBrand,
                                    avatarUrl: item.bimiAvatarUrl,
                                    colorHex: "#1A66FF",
                                    size: 40
                                )

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 4) {
                                        Text(item.senderBrand)
                                            .font(.system(size: 15, weight: .bold))
                                        if item.isCertified {
                                            Image(systemName: "checkmark.seal.fill")
                                                .font(.system(size: 12))
                                                .foregroundStyle(ChatMePalette.electricBlue)
                                        }
                                        Spacer()
                                        Text(ChatMeDateFormatter.shortRelativeTime(from: item.receivedAtUtc))
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(item.senderEmail)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }

                            Text(item.subject.isEmpty ? "(Sans objet)" : item.subject)
                                .font(.system(size: 13.5, weight: .semibold))
                                .lineLimit(2)

                            if !item.snippet.isEmpty {
                                Text(item.snippet)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }

                            HStack {
                                if item.restoredToMail {
                                    Label("Restauré dans Viple Mail", systemImage: "checkmark.circle.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(ChatMePalette.onlineGreen)
                                } else {
                                    if item.isExpired {
                                        Label("Message ChatMe expiré (10 min)", systemImage: "clock.arrow.circlepath")
                                            .font(.system(size: 11.5, weight: .medium))
                                            .foregroundStyle(.secondary)
                                    } else if !item.otpCode.isEmpty {
                                        Label("Code : \(item.otpCode)", systemImage: "lock.shield.fill")
                                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                                            .foregroundStyle(ChatMePalette.aquaMint)
                                    }

                                    Spacer()

                                    Button {
                                        restoringId = item.interceptId
                                        Task {
                                            _ = await vm.restoreInterceptedOtpMail(interceptId: item.interceptId)
                                            restoringId = nil
                                        }
                                    } label: {
                                        HStack(spacing: 5) {
                                            if restoringId == item.interceptId {
                                                ProgressView().scaleEffect(0.75)
                                            } else {
                                                Image(systemName: "arrow.uturn.backward.circle.fill")
                                            }
                                            Text("Restaurer dans Viple Mail")
                                        }
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(restoringId == item.interceptId)
                                }
                            }
                        }
                        .padding(.vertical, 5)
                    }
                }
            } header: {
                Text("Mails détectés comme codes OTP (restauration)")
            } footer: {
                Text("Restaurer un mail détecté à tort le réaffiche immédiatement comme non lu en haut de votre boîte de réception Viple Mail et retire l'alerte OTP correspondante de ChatMe.")
            }
        }
        .navigationTitle("Codes OTP")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await vm.reloadInterceptedOtpMails()
        }
        .refreshable {
            await vm.reloadInterceptedOtpMails()
        }
    }
}

// MARK: - 3. Réglages > Ajouts de fonctions > Suivis de colis Viple Delivery

public struct ChatMeDeliveryAddonDetailView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var showingFollowSheet: Bool = false
    @State private var isOpeningConversation: Bool = false

    public init() {}

    public var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(chatMeHex: "#F59E0B").opacity(0.16))
                            .frame(width: 50, height: 50)
                        Image(systemName: "shippingbox.and.arrow.backward.fill")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(Color(chatMeHex: "#F59E0B"))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Text("Viple Delivery")
                                .font(.system(size: 17, weight: .black, design: .rounded))
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        Text("Conversation officielle en lecture seule · Alertes en direct")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Button {
                    isOpeningConversation = true
                    Task {
                        if let conv = await vm.openVipleDeliveryServiceConversation() {
                            isOpeningConversation = false
                            dismiss()
                            vm.requestOpenConversation(conv.id, forceRefresh: true)
                        } else {
                            isOpeningConversation = false
                        }
                    }
                } label: {
                    HStack {
                        Label("Ouvrir la conversation Viple Delivery", systemImage: "bubble.left.and.text.bubble.right.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Spacer()
                        if isOpeningConversation {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.up.right.circle.fill")
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                    }
                }
                .disabled(isOpeningConversation)

                Button {
                    showingFollowSheet = true
                } label: {
                    Label("Suivre un colis (N° de suivi ou commande)", systemImage: "plus.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                }
            } footer: {
                Text("Vos commandes Livria liées à votre compte Viple ID sont synchronisées automatiquement, et vous pouvez ajouter n'importe quel numéro de suivi Viple Delivery ou UPS.")
            }

            Section("Colis suivis actuellement (\(vm.deliverySubscriptions.count))") {
                if vm.deliverySubscriptions.isEmpty {
                    Text("Aucun suivi manuel actif pour le moment. Touchez « Suivre un colis » ou passez commande avec votre compte Viple ID pour recevoir chaque étape dans ChatMe.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                } else {
                    ForEach(vm.deliverySubscriptions) { sub in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(sub.label.isEmpty ? (sub.trackingNumber.isEmpty ? "Commande #\(sub.orderId ?? 0)" : sub.trackingNumber) : sub.label)
                                    .font(.system(size: 15, weight: .bold))
                                Spacer()
                                Text(sub.carrier)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(ChatMePalette.starAmber.opacity(0.16)))
                                    .foregroundStyle(ChatMePalette.starAmber)
                            }

                            if !sub.trackingNumber.isEmpty {
                                Text("Suivi : \(sub.trackingNumber)")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }

                            if !sub.lastStatus.isEmpty {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(ChatMePalette.onlineGreen)
                                        .frame(width: 7, height: 7)
                                    Text(sub.lastLocation.isEmpty ? sub.lastStatus : "\(sub.lastStatus) · \(sub.lastLocation)")
                                        .font(.system(size: 13, weight: .semibold))
                                }
                            }

                            HStack {
                                if !sub.deliveryUrl.isEmpty, let url = URL(string: sub.deliveryUrl) {
                                    Button {
                                        openURL(url)
                                    } label: {
                                        Label("Portail Viple Delivery", systemImage: "safari.fill")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(ChatMePalette.electricBlue)
                                    }
                                    .buttonStyle(.plain)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    Task { await vm.unfollowDeliveryParcel(subId: sub.id) }
                                } label: {
                                    Text("Ne plus suivre")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(ChatMePalette.dangerRed)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.top, 2)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle("Viple Delivery")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingFollowSheet) {
            FollowDeliveryParcelSheet { openedConv in
                vm.requestOpenConversation(openedConv.id, forceRefresh: true)
            }
            .environmentObject(vm)
        }
        .task {
            await vm.reloadDeliverySubscriptions()
        }
        .refreshable {
            await vm.reloadDeliverySubscriptions()
        }
    }
}

public struct FollowDeliveryParcelSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public var onFollowed: ((ChatMeConversation) -> Void)? = nil

    @State private var mode: Int = 0 // 0 = N° de suivi, 1 = Commande Livria
    @State private var trackingNumber: String = ""
    @State private var orderIdString: String = ""
    @State private var accessCode: String = ""
    @State private var customLabel: String = ""
    @State private var isSubmitting: Bool = false

    public init(onFollowed: ((ChatMeConversation) -> Void)? = nil) {
        self.onFollowed = onFollowed
    }

    private var canSubmit: Bool {
        if isSubmitting { return false }
        if mode == 0 {
            return trackingNumber.trimmingCharacters(in: .whitespacesAndNewlines).count >= 4
        } else {
            return (Int(orderIdString.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0) > 0
        }
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Mode d'ajout", selection: $mode) {
                        Text("N° de suivi").tag(0)
                        Text("Commande Livria").tag(1)
                    }
                    .pickerStyle(.segmented)
                }

                if mode == 0 {
                    Section("Numéro d'expédition") {
                        TextField("Ex. VD-2026-8492 ou 1Z999AA10123456784", text: $trackingNumber)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                        TextField("Nom du colis (optionnel, ex. MacBook Pro)", text: $customLabel)
                    }
                } else {
                    Section("Référence de commande") {
                        TextField("Numéro de commande (ex. 1042)", text: $orderIdString)
                            .keyboardType(.numberPad)
                        TextField("Code de suivi reçu par mail (si autre compte)", text: $accessCode)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                        TextField("Nom du colis (optionnel)", text: $customLabel)
                    }
                }

                Section {
                    Label("Vous recevrez automatiquement un message dans la conversation en lecture seule Viple Delivery dès que votre colis franchit une nouvelle étape.", systemImage: "bell.badge.fill")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Suivre un colis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Activer") {
                        isSubmitting = true
                        let ordId = mode == 1 ? Int(orderIdString.trimmingCharacters(in: .whitespacesAndNewlines)) : nil
                        let trk = mode == 0 ? trackingNumber : ""
                        Task {
                            if let conv = await vm.followDeliveryParcel(
                                trackingNumber: trk,
                                orderId: ordId,
                                accessCode: accessCode,
                                label: customLabel
                            ) {
                                isSubmitting = false
                                dismiss()
                                onFollowed?(conv)
                            } else {
                                isSubmitting = false
                            }
                        }
                    }
                    .fontWeight(.bold)
                    .disabled(!canSubmit)
                }
            }
        }
    }
}

// MARK: - 4. « Me rappeler ce message » (Sélecteur rapide + Liste des rappels actifs)

public struct RemindMessagePickerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let message: ChatMeMessage

    @State private var customDate: Date = Date().addingTimeInterval(3600)
    @State private var noteLabel: String = ""
    @State private var isSubmitting: Bool = false

    public init(message: ChatMeMessage) {
        self.message = message
    }

    private var quickPresets: [(title: String, subtitle: String, icon: String, date: Date)] {
        let now = Date()
        let cal = Calendar.current

        let in20m = now.addingTimeInterval(20 * 60)
        let in1h = now.addingTimeInterval(60 * 60)
        let in3h = now.addingTimeInterval(3 * 3600)

        var tonightComps = cal.dateComponents([.year, .month, .day], from: now)
        tonightComps.hour = 20
        tonightComps.minute = 0
        let rawTonight = cal.date(from: tonightComps) ?? now.addingTimeInterval(4 * 3600)
        let tonight = rawTonight > now.addingTimeInterval(900) ? rawTonight : now.addingTimeInterval(4 * 3600)

        let tomorrowBase = cal.date(byAdding: .day, value: 1, to: now) ?? now.addingTimeInterval(86_400)
        var tomComps = cal.dateComponents([.year, .month, .day], from: tomorrowBase)
        tomComps.hour = 9
        tomComps.minute = 0
        let tomorrowMorning = cal.date(from: tomComps) ?? now.addingTimeInterval(14 * 3600)

        return [
            ("Dans 20 minutes", ChatMeDateFormatter.scheduledSummaryText(for: in20m), "clock.fill", in20m),
            ("Dans 1 heure", ChatMeDateFormatter.scheduledSummaryText(for: in1h), "hourglass", in1h),
            ("Dans 3 heures", ChatMeDateFormatter.scheduledSummaryText(for: in3h), "clock.badge.checkmark.fill", in3h),
            ("Ce soir", ChatMeDateFormatter.scheduledSummaryText(for: tonight), "moon.stars.fill", tonight),
            ("Demain matin (09:00)", ChatMeDateFormatter.scheduledSummaryText(for: tomorrowMorning), "sun.horizon.fill", tomorrowMorning)
        ]
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Message à rappeler") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(message.senderName)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Text(message.body.isEmpty ? "Média / Pièce jointe" : message.body)
                            .font(.system(size: 13.5))
                            .lineLimit(3)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)

                    TextField("Note personnelle (optionnelle, ex. Répondre au devis)", text: $noteLabel)
                }

                Section("Rappel rapide en 1 toucher") {
                    ForEach(Array(quickPresets.enumerated()), id: \.offset) { _, preset in
                        Button {
                            triggerSave(at: preset.date)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: preset.icon)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.title)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.primary)
                                    Text(preset.subtitle)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .disabled(isSubmitting)
                    }
                }

                Section("Date et heure personnalisées") {
                    DatePicker(
                        "Échéance",
                        selection: $customDate,
                        in: Date().addingTimeInterval(60)...,
                        displayedComponents: [.date, .hourAndMinute]
                    )

                    Button {
                        triggerSave(at: customDate)
                    } label: {
                        HStack {
                            Spacer()
                            if isSubmitting {
                                ProgressView()
                            } else {
                                Label("Programmer ce rappel", systemImage: "bell.badge.fill")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                            }
                            Spacer()
                        }
                    }
                    .disabled(isSubmitting)
                }
            }
            .navigationTitle("Me rappeler ce message")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
        }
    }

    private func triggerSave(at date: Date) {
        guard !isSubmitting else { return }
        isSubmitting = true
        Task {
            let ok = await vm.createMessageReminder(for: message, at: date, label: noteLabel)
            isSubmitting = false
            if ok {
                dismiss()
            }
        }
    }
}

public struct ActiveRemindersSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public var onSelectReminder: ((ChatMeMessageReminder) -> Void)? = nil

    public init(onSelectReminder: ((ChatMeMessageReminder) -> Void)? = nil) {
        self.onSelectReminder = onSelectReminder
    }

    private var firedReminders: [ChatMeMessageReminder] {
        vm.reminders.filter { $0.isFired }
    }

    private var pendingReminders: [ChatMeMessageReminder] {
        vm.reminders.filter { !$0.isFired }
    }

    public var body: some View {
        NavigationStack {
            List {
                if vm.reminders.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "bell.badge")
                                .font(.system(size: 34))
                                .foregroundStyle(ChatMePalette.electricBlue)
                            Text("Aucun rappel en cours")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            Text("Maintenez le doigt sur n'importe quel message dans une discussion puis choisissez « Me rappeler ce message… ».")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                    }
                }

                if !firedReminders.isEmpty {
                    Section("À traiter maintenant") {
                        ForEach(firedReminders) { rem in
                            reminderRow(rem, isFired: true)
                        }
                    }
                }

                if !pendingReminders.isEmpty {
                    Section("Rappels programmés") {
                        ForEach(pendingReminders) { rem in
                            reminderRow(rem, isFired: false)
                        }
                    }
                }
            }
            .navigationTitle("Mes rappels")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }

    private func reminderRow(_ rem: ChatMeMessageReminder, isFired: Bool) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label(
                    rem.conversationTitle,
                    systemImage: isFired ? "bell.and.waves.left.and.right.fill" : "clock.badge"
                )
                .font(.system(size: 14.5, weight: .bold))
                .foregroundStyle(isFired ? ChatMePalette.starAmber : ChatMePalette.electricBlue)

                Spacer()

                Text(ChatMeDateFormatter.scheduledSummaryText(from: rem.remindAtUtc))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            if !rem.label.isEmpty {
                Text("📌 \(rem.label)")
                    .font(.system(size: 13, weight: .semibold))
            }

            Text("\(rem.senderName) : \(rem.messageSnippet)")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .lineLimit(2)

            HStack(spacing: 10) {
                Button {
                    dismiss()
                    if let cb = onSelectReminder {
                        cb(rem)
                    } else {
                        vm.openReminder(rem)
                    }
                } label: {
                    Label("Voir le message", systemImage: "arrow.turn.down.right")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    Task { await vm.dismissReminder(rem.id) }
                } label: {
                    Label(isFired ? "Terminé" : "Annuler", systemImage: isFired ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(isFired ? ChatMePalette.onlineGreen : .secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 4)
    }
}
