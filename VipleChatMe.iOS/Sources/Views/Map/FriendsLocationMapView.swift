import SwiftUI
import MapKit
import CoreLocation
import Combine

// MARK: - Onglet 2 : Carte en Direct de la Position des Amis (`FriendsLocationMapView.swift` • Swift 6)

@MainActor
public final class ChatMeLocationCoordinator: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published public var myCoordinate: CLLocationCoordinate2D? = nil
    @Published public var myAccuracy: Double = 25
    @Published public var authorizationStatus: CLAuthorizationStatus = .notDetermined

    private let manager = CLLocationManager()

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        authorizationStatus = manager.authorizationStatus
    }

    public func requestAndRefreshLocation() {
        let status = manager.authorizationStatus
        authorizationStatus = status
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        }
    }

    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.authorizationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.manager.requestLocation()
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        let coord = loc.coordinate
        let acc = max(10, loc.horizontalAccuracy)
        Task { @MainActor [weak self] in
            self?.myCoordinate = coord
            self?.myAccuracy = acc
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

public struct FriendsLocationMapView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @StateObject private var locCoordinator = ChatMeLocationCoordinator()
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522),
            span: MKCoordinateSpan(latitudeDelta: 0.14, longitudeDelta: 0.14)
        )
    )
    @State private var selectedPin: ChatMeFriendLocationPin? = nil
    @State private var profileToInspect: ChatMeUser? = nil
    @State private var sharingEnabled: Bool = false
    @State private var statusPlaceLabel: String = ""

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Map(position: $cameraPosition) {
                    if sharingEnabled, let myCoord = locCoordinator.myCoordinate {
                        MapCircle(center: myCoord, radius: max(35, locCoordinator.myAccuracy))
                            .foregroundStyle(ChatMePalette.electricBlue.opacity(0.16))
                            .stroke(ChatMePalette.electricBlue.opacity(0.45), lineWidth: 1)

                        Annotation("Moi", coordinate: myCoord) {
                            VStack(spacing: 4) {
                                ChatMeAvatarView(
                                    name: vm.me.displayName,
                                    avatarUrl: vm.me.avatarUrl,
                                    colorHex: vm.me.avatarColor,
                                    size: 46,
                                    isOnline: true
                                )
                                .padding(3)
                                .background(Circle().fill(Color.white))
                                .shadow(color: ChatMePalette.electricBlue.opacity(0.45), radius: 8, y: 4)

                                Text("Vous")
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(ChatMePalette.electricBlue))
                            }
                        }
                    }

                    ForEach(vm.friendsLocations) { pin in
                        let coord = CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude)

                        MapCircle(center: coord, radius: max(40, pin.accuracy))
                            .foregroundStyle(ChatMePalette.aquaMint.opacity(0.14))

                        Annotation(pin.user.displayName, coordinate: coord) {
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                    selectedPin = pin
                                    cameraPosition = .region(
                                        MKCoordinateRegion(
                                            center: coord,
                                            span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025)
                                        )
                                    )
                                }
                            } label: {
                                VStack(spacing: 4) {
                                    ChatMeAvatarView(
                                        name: pin.user.displayName,
                                        avatarUrl: pin.user.avatarUrl,
                                        colorHex: pin.user.avatarColor,
                                        size: selectedPin?.id == pin.id ? 54 : 46,
                                        isOnline: pin.user.isOnline
                                    )
                                    .padding(3)
                                    .background(
                                        Circle()
                                            .fill(selectedPin?.id == pin.id ? ChatMePalette.aquaMint : Color.white)
                                    )
                                    .shadow(color: .black.opacity(0.28), radius: 8, y: 4)

                                    Text(pin.user.firstName.isEmpty ? pin.user.displayName : pin.user.firstName)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(
                                            Capsule()
                                                .fill(ChatMePalette.cardBackground(for: colorScheme).opacity(0.95))
                                                .shadow(color: .black.opacity(0.16), radius: 4, y: 2)
                                        )
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .mapStyle(.standard(elevation: .realistic))
                .ignoresSafeArea(edges: .top)

                VStack(spacing: 12) {
                    topFloatingControls
                        .padding(.top, 8)

                    Spacer()

                    if let pin = selectedPin {
                        selectedFriendCard(pin)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else {
                        friendsCarouselStrip
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
            .navigationTitle("Carte des amis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await vm.reloadFriendsMap() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15, weight: .bold))
                    }
                }
            }
            .task {
                sharingEnabled = vm.me.locationSharingEnabled
                locCoordinator.requestAndRefreshLocation()
                await vm.reloadFriendsMap()
                fitInitialRegion()
            }
            .onChange(of: locCoordinator.myCoordinate?.latitude) { _, _ in
                guard let coord = locCoordinator.myCoordinate else { return }
                if sharingEnabled {
                    Task {
                        await vm.updateMyLocation(
                            latitude: coord.latitude,
                            longitude: coord.longitude,
                            accuracy: locCoordinator.myAccuracy,
                            label: statusPlaceLabel.isEmpty ? "En déplacement" : statusPlaceLabel,
                            sharingEnabled: true
                        )
                    }
                }
            }
            .sheet(item: $profileToInspect) { user in
                NavigationStack {
                    UserProfileDetailView(initialUser: user)
                        .environmentObject(vm)
                }
            }
        }
    }

    private var topFloatingControls: some View {
        HStack(spacing: 10) {
            HStack(spacing: 9) {
                Image(systemName: sharingEnabled ? "location.fill" : "location.slash.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(sharingEnabled ? ChatMePalette.onlineGreen : .secondary)

                VStack(alignment: .leading, spacing: 1) {
                    Text(sharingEnabled ? "Position visible par mes amis" : "Position masquée")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    Text("\(vm.friendsLocations.count) ami(s) sur la carte")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                Toggle("", isOn: $sharingEnabled)
                    .labelsHidden()
                    .tint(ChatMePalette.onlineGreen)
                    .onChange(of: sharingEnabled) { _, enabled in
                        locCoordinator.requestAndRefreshLocation()
                        let coord = locCoordinator.myCoordinate ?? CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522)
                        Task {
                            await vm.updateMyLocation(
                                latitude: coord.latitude,
                                longitude: coord.longitude,
                                accuracy: locCoordinator.myAccuracy,
                                label: enabled ? "Position partagée" : "",
                                sharingEnabled: enabled
                            )
                        }
                    }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
            )

            Button {
                recenterCamera()
            } label: {
                Image(systemName: "location.viewfinder")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(ChatMePalette.electricBlue)
                    .frame(width: 46, height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
                    )
            }
        }
    }

    private var friendsCarouselStrip: some View {
        Group {
            if vm.friendsLocations.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 24))
                        .foregroundStyle(ChatMePalette.electricBlue)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Aucun ami n'affiche sa position pour le moment")
                            .font(.system(size: 13.5, weight: .bold))
                        Text("Activez le partage ci-dessus pour permettre à vos amis de vous retrouver.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(vm.friendsLocations) { pin in
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                    selectedPin = pin
                                    cameraPosition = .region(
                                        MKCoordinateRegion(
                                            center: CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude),
                                            span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025)
                                        )
                                    )
                                }
                            } label: {
                                HStack(spacing: 9) {
                                    ChatMeAvatarView(
                                        name: pin.user.displayName,
                                        avatarUrl: pin.user.avatarUrl,
                                        colorHex: pin.user.avatarColor,
                                        size: 38,
                                        isOnline: pin.user.isOnline
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pin.user.displayName)
                                            .font(.system(size: 13.5, weight: .bold))
                                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                        Text(distanceAndTimeSubtitle(for: pin))
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(.ultraThinMaterial)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func selectedFriendCard(_ pin: ChatMeFriendLocationPin) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ChatMeAvatarView(
                    name: pin.user.displayName,
                    avatarUrl: pin.user.avatarUrl,
                    colorHex: pin.user.avatarColor,
                    size: 52,
                    isOnline: pin.user.isOnline
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(pin.user.displayName)
                            .font(.system(size: 17, weight: .black, design: .rounded))
                        if pin.user.isVerified {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                    }
                    Text(pin.label.isEmpty ? distanceAndTimeSubtitle(for: pin) : "\(pin.label) · \(distanceAndTimeSubtitle(for: pin))")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        selectedPin = nil
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 10) {
                Button {
                    Task {
                        if let conv = await vm.startDirectConversation(with: pin.user.id) {
                            vm.selectedTab = .chats
                            vm.activeOpenConversationId = conv.id
                        }
                    }
                } label: {
                    Label("Écrire", systemImage: "bubble.left.fill")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.brandGradient))
                        .foregroundStyle(.white)
                }

                Button {
                    Task { await vm.startCall(with: pin.user, isVideo: false) }
                } label: {
                    Label("Appeler", systemImage: "phone.fill")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.aquaMint.opacity(0.18)))
                        .foregroundStyle(ChatMePalette.aquaMint)
                }

                Button {
                    profileToInspect = pin.user
                } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 17, weight: .bold))
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.regularMaterial)
                .shadow(color: .black.opacity(0.2), radius: 16, y: 6)
        )
    }

    private func distanceAndTimeSubtitle(for pin: ChatMeFriendLocationPin) -> String {
        let timeStr = ChatMeDateFormatter.shortRelativeTime(from: pin.updatedAtUtc)
        if let myCoord = locCoordinator.myCoordinate {
            let meLoc = CLLocation(latitude: myCoord.latitude, longitude: myCoord.longitude)
            let peerLoc = CLLocation(latitude: pin.latitude, longitude: pin.longitude)
            let meters = meLoc.distance(from: peerLoc)
            let distLabel = meters < 1000
                ? "\(Int(meters.rounded())) m"
                : String(format: "%.1f km", meters / 1000.0)
            return timeStr.isEmpty ? "À \(distLabel)" : "À \(distLabel) · \(timeStr)"
        }
        return timeStr.isEmpty ? "@\(pin.user.handle)" : "Mis à jour \(timeStr)"
    }

    private func recenterCamera() {
        if let myCoord = locCoordinator.myCoordinate {
            withAnimation {
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: myCoord,
                        span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
                    )
                )
            }
        } else {
            locCoordinator.requestAndRefreshLocation()
            fitInitialRegion()
        }
    }

    private func fitInitialRegion() {
        if let first = vm.friendsLocations.first {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: first.latitude, longitude: first.longitude),
                    span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
                )
            )
        } else if let myCoord = locCoordinator.myCoordinate {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: myCoord,
                    span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)
                )
            )
        }
    }
}
