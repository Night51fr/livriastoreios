import SwiftUI
import AuthenticationServices

// MARK: - Connexion & Inscription Viple Live ID « Viple ChatMe » (`ChatMeAuthView.swift` • Swift 6)

public struct ChatMeAuthView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    public enum AuthMode: String, CaseIterable, Sendable {
        case login = "Se connecter"
        case register = "Créer un compte"
    }

    @State private var mode: AuthMode = .login
    @State private var email: String = ""
    @State private var password: String = ""

    // Création d'un compte Viple Live ID
    @State private var useVipleMailDomain: Bool = true
    @State private var vipleMailHandle: String = ""
    @State private var customSignupEmail: String = ""
    @State private var signupPassword: String = ""
    @State private var firstName: String = ""
    @State private var lastName: String = ""

    // Onboarding Sign in with Apple
    @State private var appleVipleHandle: String = ""
    @State private var appleFirst: String = ""
    @State private var appleLast: String = ""
    @State private var appleLinkExisting: Bool = false
    @State private var appleExistingEmail: String = ""
    @State private var appleExistingPassword: String = ""

    public init() {}

    public var body: some View {
        ZStack {
            ChatMePalette.authBackdropGradient(for: colorScheme)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    heroHeader

                    if vm.pendingAppleUserId != nil {
                        appleOnboardingCard
                    } else {
                        if let crossAccount = vm.detectedCrossAppAccount {
                            crossAppSSOBanner(crossAccount)
                        }

                        modePicker

                        if let err = vm.authErrorMessage, !err.isEmpty {
                            HStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.yellow)
                                Text(err)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                            }
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(Color.red.opacity(0.28))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(Color.red.opacity(0.5), lineWidth: 1)
                                    )
                            )
                        }

                        if mode == .login {
                            loginCard
                        } else {
                            registerCard
                        }

                        oidcAndAppleCard
                    }

                    Text("Viple ChatMe pour iOS · Connexion sécurisée Viple Live ID (identity-v2.viple.digital)")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.58))
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 24)
            }
        }
        .onChange(of: vm.pendingAppleUserId) { _, val in
            if val != nil {
                appleFirst = vm.pendingAppleFirstName
                appleLast = vm.pendingAppleLastName
                let seed = "\(appleFirst).\(appleLast)"
                    .folding(options: .diacriticInsensitive, locale: .current)
                    .lowercased()
                    .filter { $0.isLetter || $0.isNumber || $0 == "." }
                if appleVipleHandle.isEmpty {
                    appleVipleHandle = seed
                }
            }
        }
    }

    // MARK: - En-tête

    private var heroHeader: some View {
        VStack(spacing: 12) {
            HStack {
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(ChatMePalette.aquaMint)
                    Text("SSO VIPLE LIVE ID")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.white.opacity(0.14)))
                Spacer()
            }

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(ChatMePalette.brandGradient)
                .frame(width: 78, height: 78)
                .shadow(color: ChatMePalette.electricBlue.opacity(0.5), radius: 18, y: 8)
                .overlay(
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.white)
                )

            Text("Viple ChatMe")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundStyle(.white)

            Text("Discussions instantanées, messages vocaux, groupes, Stories 24h et appels audio/vidéo reliés à votre Viple Live ID.")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.82))
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Détection Automatique Session Viple sur l'iPhone

    private func crossAppSSOBanner(_ account: ChatMeCrossAppAccount) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ChatMeAvatarView(
                    name: account.displayName,
                    avatarUrl: account.avatarUrl,
                    size: 46,
                    isOnline: true
                )
                VStack(alignment: .leading, spacing: 3) {
                    Text("COMPTE VIPLE LIVE ID DÉTECTÉ")
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.aquaMint)
                    Text(account.displayName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                    Text(account.email)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
            }

            Button {
                Task { await vm.continueWithCrossAppAccount(account) }
            } label: {
                HStack(spacing: 8) {
                    if vm.isBusyAuth {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "bolt.fill")
                    }
                    Text("Continuer en tant que \(account.displayName)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.brandGradient))
                .foregroundStyle(.white)
            }
            .disabled(vm.isBusyAuth)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(ChatMePalette.aquaMint.opacity(0.45), lineWidth: 1)
                )
        )
    }

    private var modePicker: some View {
        HStack(spacing: 6) {
            ForEach(AuthMode.allCases, id: \.rawValue) { tab in
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        mode = tab
                        vm.authErrorMessage = nil
                    }
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(mode == tab ? Color.white : Color.clear)
                        )
                        .foregroundStyle(mode == tab ? Color(chatMeHex: "#09152E") : .white.opacity(0.8))
                }
            }
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.11)))
    }

    // MARK: - Formulaire Connexion Viple Live ID

    private var loginCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Connexion Viple Live ID")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            VStack(spacing: 11) {
                HStack(spacing: 10) {
                    Image(systemName: "envelope.fill")
                        .foregroundStyle(.white.opacity(0.65))
                        .frame(width: 20)
                    TextField("Adresse @viplemail.fr ou e-mail Viple", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .foregroundStyle(.white)
                }
                .padding(13)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.09)))

                HStack(spacing: 10) {
                    Image(systemName: "key.fill")
                        .foregroundStyle(.white.opacity(0.65))
                        .frame(width: 20)
                    SecureField("Mot de passe Viple Live ID", text: $password)
                        .foregroundStyle(.white)
                }
                .padding(13)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.09)))
            }

            Button {
                Task { await vm.signInWithVipleCredentials(email: email, password: password) }
            } label: {
                HStack(spacing: 8) {
                    if vm.isBusyAuth {
                        ProgressView().tint(.white)
                    }
                    Text("Se connecter à Viple ChatMe")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(ChatMePalette.brandGradient))
                .foregroundStyle(.white)
            }
            .disabled(vm.isBusyAuth)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
        )
    }

    // MARK: - Formulaire Création Viple Live ID

    private var registerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Nouveau compte Viple Live ID")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            HStack(spacing: 10) {
                TextField("Prénom", text: $firstName)
                    .padding(13)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.09)))
                    .foregroundStyle(.white)

                TextField("Nom", text: $lastName)
                    .padding(13)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.09)))
                    .foregroundStyle(.white)
            }

            Toggle(isOn: $useVipleMailDomain) {
                Text("Créer une adresse @viplemail.fr gratuite")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .tint(ChatMePalette.aquaMint)

            if useVipleMailDomain {
                HStack(spacing: 6) {
                    TextField("identifiant", text: $vipleMailHandle)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .foregroundStyle(.white)
                    Text("@viplemail.fr")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(ChatMePalette.aquaMint)
                }
                .padding(13)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.09)))
            } else {
                TextField("Votre adresse e-mail", text: $customSignupEmail)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .padding(13)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.09)))
                    .foregroundStyle(.white)
            }

            SecureField("Choisir un mot de passe (8 caractères min.)", text: $signupPassword)
                .padding(13)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.09)))
                .foregroundStyle(.white)

            Button {
                let resolvedEmail = useVipleMailDomain
                    ? "\(vipleMailHandle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())@viplemail.fr"
                    : customSignupEmail
                let fullName = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
                Task {
                    await vm.registerVipleLiveID(
                        email: resolvedEmail,
                        password: signupPassword,
                        firstName: firstName,
                        lastName: lastName,
                        displayName: fullName
                    )
                }
            } label: {
                HStack(spacing: 8) {
                    if vm.isBusyAuth { ProgressView().tint(.white) }
                    Text("Créer mon Viple Live ID & ouvrir ChatMe")
                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(ChatMePalette.brandGradient))
                .foregroundStyle(.white)
            }
            .disabled(vm.isBusyAuth)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
        )
    }

    // MARK: - Connexion OIDC Navigateur Intégré & Sign in with Apple

    private var oidcAndAppleCard: some View {
        VStack(spacing: 12) {
            Button {
                Task { await vm.signInWithOIDCBrowser() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "person.badge.key.fill")
                        .font(.system(size: 16, weight: .bold))
                    Text("Continuer avec le SSO Web Viple Live ID")
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.13))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.24), lineWidth: 1))
                )
                .foregroundStyle(.white)
            }
            .disabled(vm.isBusyAuth)

            SignInWithAppleButton(.signIn) { request in
                request.requestedScopes = [.fullName, .email]
            } onCompletion: { result in
                if case .success(let auth) = result,
                   let cred = auth.credential as? ASAuthorizationAppleIDCredential {
                    let tokenStr = cred.identityToken.flatMap { String(data: $0, encoding: .utf8) }
                    Task {
                        await vm.handleAppleSignIn(
                            appleUserId: cred.user,
                            email: cred.email,
                            firstName: cred.fullName?.givenName,
                            lastName: cred.fullName?.familyName,
                            identityToken: tokenStr
                        )
                    }
                }
            }
            .signInWithAppleButtonStyle(.white)
            .frame(height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    // MARK: - Finalisation Sign in with Apple

    private var appleOnboardingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Finaliser votre Viple Live ID")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Toggle("J'ai déjà un compte Viple Live ID", isOn: $appleLinkExisting)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.white)
                .tint(ChatMePalette.aquaMint)

            if appleLinkExisting {
                TextField("Adresse Viple Live ID existante", text: $appleExistingEmail)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .padding(13)
                    .background(RoundedRectangle(cornerRadius: 13).fill(Color.white.opacity(0.1)))
                    .foregroundStyle(.white)

                SecureField("Mot de passe", text: $appleExistingPassword)
                    .padding(13)
                    .background(RoundedRectangle(cornerRadius: 13).fill(Color.white.opacity(0.1)))
                    .foregroundStyle(.white)

                Button("Associer mon compte Viple Live ID") {
                    Task {
                        await vm.linkExistingVipleAccountToApple(
                            email: appleExistingEmail,
                            password: appleExistingPassword
                        )
                    }
                }
                .font(.system(size: 15, weight: .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(RoundedRectangle(cornerRadius: 14).fill(ChatMePalette.brandGradient))
                .foregroundStyle(.white)
            } else {
                HStack(spacing: 10) {
                    TextField("Prénom", text: $appleFirst)
                        .padding(13)
                        .background(RoundedRectangle(cornerRadius: 13).fill(Color.white.opacity(0.1)))
                        .foregroundStyle(.white)
                    TextField("Nom", text: $appleLast)
                        .padding(13)
                        .background(RoundedRectangle(cornerRadius: 13).fill(Color.white.opacity(0.1)))
                        .foregroundStyle(.white)
                }

                HStack {
                    TextField("identifiant", text: $appleVipleHandle)
                        .textInputAutocapitalization(.never)
                        .foregroundStyle(.white)
                    Text("@viplemail.fr")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(ChatMePalette.aquaMint)
                }
                .padding(13)
                .background(RoundedRectangle(cornerRadius: 13).fill(Color.white.opacity(0.1)))

                Button("Activer mon compte Viple ChatMe") {
                    Task {
                        await vm.completeAppleOnboarding(
                            vipleMailUser: appleVipleHandle,
                            firstName: appleFirst,
                            lastName: appleLast,
                            displayName: "\(appleFirst) \(appleLast)".trimmingCharacters(in: .whitespaces)
                        )
                    }
                }
                .font(.system(size: 15, weight: .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(RoundedRectangle(cornerRadius: 14).fill(ChatMePalette.brandGradient))
                .foregroundStyle(.white)
            }

            Button("Annuler") {
                vm.pendingAppleUserId = nil
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white.opacity(0.75))
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 22).fill(Color.white.opacity(0.09)))
    }
}
