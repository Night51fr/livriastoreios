import SwiftUI
import MapKit
import CoreLocation
import Combine
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Onglet Carte & Partage de Position en Direct Enrichi (`FriendsLocationMapView.swift` • Swift 6)

@MainActor
public final class ChatMeLocationCoordinator: NSObject, ObservableObject, CLLocationManagerDelegate {
    public static let shared = ChatMeLocationCoordinator()

    @Published public var myCoordinate: CLLocationCoordinate2D? = nil
    @Published public var myAccuracy: Double = 18
    @Published public var mySpeedMps: Double = 0
    @Published public var myHeading: Double = -1
    @Published public var myAddressText: String = ""
    @Published public var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published public private(set) var isContinuousTracking: Bool = false

    private let manager = CLLocationManager()
    private var lastGeocodedLocation: CLLocation? = nil
    private var lastGeocodeDate: Date = .distantPast

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 8
        authorizationStatus = manager.authorizationStatus
    }

    public func requestAndRefreshLocation(continuous: Bool = false) {
        let status = manager.authorizationStatus
        authorizationStatus = status
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            if continuous {
                startLiveTracking()
            } else {
                manager.requestLocation()
            }
        }
    }

    public func startLiveTracking() {
        let status = manager.authorizationStatus
        authorizationStatus = status
        guard status == .authorizedWhenInUse || status == .authorizedAlways else {
            manager.requestWhenInUseAuthorization()
            return
        }
        if !isContinuousTracking {
            isContinuousTracking = true
            manager.startUpdatingLocation()
            #if os(iOS)
            if CLLocationManager.headingAvailable() {
                manager.startUpdatingHeading()
            }
            #endif
        } else {
            manager.requestLocation()
        }
    }

    public func stopLiveTracking() {
        guard isContinuousTracking else { return }
        isContinuousTracking = false
        manager.stopUpdatingLocation()
        #if os(iOS)
        manager.stopUpdatingHeading()
        #endif
    }

    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.authorizationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                if self.isContinuousTracking {
                    self.manager.startUpdatingLocation()
                } else {
                    self.manager.requestLocation()
                }
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        let coord = loc.coordinate
        let acc = max(5, loc.horizontalAccuracy)
        let spd = max(0, loc.speed)
        let crs = loc.course
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.myCoordinate = coord
            self.myAccuracy = acc
            self.mySpeedMps = spd
            if crs >= 0 {
                self.myHeading = crs
            }
            await self.reverseGeocodeIfNeeded(location: loc)
        }
    }

    #if os(iOS)
    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let hdg = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        Task { @MainActor [weak self] in
            if hdg >= 0 {
                self?.myHeading = hdg
            }
        }
    }
    #endif

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    private func reverseGeocodeIfNeeded(location: CLLocation) async {
        let now = Date()
        if let prev = lastGeocodedLocation,
           location.distance(from: prev) < 30,
           now.timeIntervalSince(lastGeocodeDate) < 20,
           !myAddressText.isEmpty {
            return
        }
        lastGeocodedLocation = location
        lastGeocodeDate = now

        do {
            let placemarks = try await CLGeocoder().reverseGeocodeLocation(location)
            if let pm = placemarks.first {
                var parts: [String] = []
                if let street = pm.thoroughfare, !street.isEmpty {
                    if let num = pm.subThoroughfare, !num.isEmpty {
                        parts.append("\(num) \(street)")
                    } else {
                        parts.append(street)
                    }
                } else if let name = pm.name, !name.isEmpty {
                    parts.append(name)
                }
                if let city = pm.locality, !city.isEmpty {
                    parts.append(city)
                }
                let formatted = parts.joined(separator: ", ")
                if !formatted.isEmpty {
                    self.myAddressText = formatted
                }
            }
        } catch {}
    }
}

public struct FriendsLocationMapView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    @ObservedObject private var locCoordinator = ChatMeLocationCoordinator.shared

    public enum MapVisualMode: String, CaseIterable, Identifiable {
        case standard = "Plan 3D"
        case hybrid = "Hybride"
        case satellite = "Satellite"
        public var id: String { rawValue }
    }

    @State private var visualMode: MapVisualMode = .standard
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522),
            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
        )
    )
    @State private var selectedPin: ChatMeFriendLocationPin? = nil
    @State private var selectedMoment: ChatMeMapMoment? = nil
    @State private var showPublicMoments: Bool = true
    @State private var profileToInspect: ChatMeUser? = nil
    @State private var sharingEnabled: Bool = false
    @State private var selectedDurationMinutes: Int = 0 // 0 = continu, 15, 60, 480
    @State private var statusPlaceLabel: String = ""
    @State private var showingStatusSheet: Bool = false

    private let quickStatuses = ["📍 En direct", "🚗 En route", "🏢 Au bureau", "☕ Dispo café", "🏠 À la maison", "🎉 En soirée"]

    public init() {}

    private var selectedMapStyle: MapStyle {
        switch visualMode {
        case .standard: return .standard(elevation: .realistic)
        case .hybrid: return .hybrid(elevation: .realistic)
        case .satellite: return .imagery(elevation: .realistic)
        }
    }

    public var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Map(position: $cameraPosition) {
                    if sharingEnabled, let myCoord = locCoordinator.myCoordinate {
                        MapCircle(center: myCoord, radius: max(20, locCoordinator.myAccuracy))
                            .foregroundStyle(ChatMePalette.electricBlue.opacity(0.16))
                            .stroke(ChatMePalette.electricBlue.opacity(0.45), lineWidth: 1)

                        Annotation("Moi", coordinate: myCoord) {
                            VStack(spacing: 4) {
                                ZStack(alignment: .topTrailing) {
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

                                    if locCoordinator.mySpeedMps > 1.0 {
                                        Text("\(Int((locCoordinator.mySpeedMps * 3.6).rounded())) km/h")
                                            .font(.system(size: 9, weight: .black, design: .rounded))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(ChatMePalette.onlineGreen))
                                            .offset(x: 10, y: -6)
                                    }
                                }

                                Text(statusPlaceLabel.isEmpty ? "Vous (en direct)" : statusPlaceLabel)
                                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(ChatMePalette.electricBlue))
                            }
                        }
                    }

                    ForEach(vm.friendsLocations) { pin in
                        let coord = CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude)

                        MapCircle(center: coord, radius: max(25, pin.accuracy))
                            .foregroundStyle(ChatMePalette.aquaMint.opacity(0.14))

                        Annotation(pin.user.displayName, coordinate: coord) {
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                    selectedPin = pin
                                    cameraPosition = .region(
                                        MKCoordinateRegion(
                                            center: coord,
                                            span: MKCoordinateSpan(latitudeDelta: 0.018, longitudeDelta: 0.018)
                                        )
                                    )
                                }
                            } label: {
                                VStack(spacing: 4) {
                                    ZStack(alignment: .topTrailing) {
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

                                        if pin.speedMps > 1.1 {
                                            Text("\(Int((pin.speedMps * 3.6).rounded())) km/h")
                                                .font(.system(size: 9, weight: .black, design: .rounded))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(ChatMePalette.electricBlue))
                                                .offset(x: 10, y: -6)
                                        }
                                    }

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

                    if showPublicMoments {
                        ForEach(vm.mapMoments) { moment in
                            let mCoord = CLLocationCoordinate2D(latitude: moment.latitude, longitude: moment.longitude)
                            Annotation(moment.placeLabel, coordinate: mCoord) {
                                Button {
                                    selectedPin = nil
                                    selectedMoment = moment
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: moment.kind == "clip" ? "play.rectangle.fill" : "sparkles")
                                            .font(.system(size: 11, weight: .bold))
                                        Text(moment.placeLabel)
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .lineLimit(1)
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .background(ChatMePalette.violetPulse, in: Capsule())
                                    .shadow(radius: 5)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .mapStyle(selectedMapStyle)
                .ignoresSafeArea(edges: .top)

                VStack(spacing: 10) {
                    topFloatingControls
                        .padding(.top, 8)

                    if sharingEnabled {
                        liveSharingStatusStrip
                    }

                    Spacer()

                    if let moment = selectedMoment {
                        HStack(spacing: 12) {
                            if let mUrl = ChatMeSocialMediaURL.resolve(moment.mediaUrl), !moment.mediaUrl.isEmpty, moment.kind == "story" {
                                AsyncImage(url: mUrl) { phase in
                                    if case .success(let img) = phase {
                                        img.resizable().scaledToFill()
                                    } else {
                                        Color.secondary.opacity(0.2)
                                    }
                                }
                                .frame(width: 54, height: 54)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            } else {
                                Image(systemName: "play.rectangle.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(.white)
                                    .frame(width: 54, height: 54)
                                    .background(ChatMePalette.violetPulse, in: RoundedRectangle(cornerRadius: 12))
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text("📍 Moment public · \(moment.placeLabel)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(ChatMePalette.violetPulse)
                                Text(moment.author?.displayName ?? "Membre")
                                    .font(.system(size: 14.5, weight: .bold))
                                if !moment.caption.isEmpty {
                                    Text(moment.caption).font(.system(size: 12.5)).foregroundStyle(.secondary).lineLimit(2)
                                }
                            }
                            Spacer()
                            Button {
                                selectedMoment = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(14)
                        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    } else if let pin = selectedPin {
                        selectedFriendCard(pin)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else {
                        friendsCarouselStrip
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
            .navigationTitle("Carte en direct")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Style de carte", selection: $visualMode) {
                            ForEach(MapVisualMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                    } label: {
                        Image(systemName: "map.fill")
                            .font(.system(size: 15, weight: .bold))
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showPublicMoments.toggle()
                    } label: {
                        Image(systemName: showPublicMoments ? "sparkles" : "sparkles.slash")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(showPublicMoments ? ChatMePalette.violetPulse : .secondary)
                    }
                    .accessibilityLabel("Afficher ou masquer les Moments publics")

                    Button {
                        Task {
                            await vm.reloadFriendsMap()
                            await vm.reloadMapMoments()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15, weight: .bold))
                    }
                }
            }
            .task {
                sharingEnabled = vm.me.locationSharingEnabled
                locCoordinator.requestAndRefreshLocation(continuous: sharingEnabled)
                await vm.reloadFriendsMap()
                await vm.reloadMapMoments()
                fitInitialRegion()

                // Boucle temps réel de rafraîchissement GPS et amis
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 10_000_000_000)
                    guard !Task.isCancelled else { break }
                    if sharingEnabled, let coord = locCoordinator.myCoordinate {
                        await vm.updateMyLocation(
                            latitude: coord.latitude,
                            longitude: coord.longitude,
                            accuracy: locCoordinator.myAccuracy,
                            label: statusPlaceLabel.isEmpty ? "En direct" : statusPlaceLabel,
                            sharingEnabled: true,
                            speedMps: locCoordinator.mySpeedMps,
                            heading: locCoordinator.myHeading,
                            addressText: locCoordinator.myAddressText
                        )
                    } else {
                        await vm.reloadFriendsMap()
                    }
                }
            }
            .onChange(of: locCoordinator.myCoordinate?.latitude) { _, _ in
                guard sharingEnabled, let coord = locCoordinator.myCoordinate else { return }
                Task {
                    await vm.updateMyLocation(
                        latitude: coord.latitude,
                        longitude: coord.longitude,
                        accuracy: locCoordinator.myAccuracy,
                        label: statusPlaceLabel.isEmpty ? "En direct" : statusPlaceLabel,
                        sharingEnabled: true,
                        speedMps: locCoordinator.mySpeedMps,
                        heading: locCoordinator.myHeading,
                        addressText: locCoordinator.myAddressText
                    )
                }
            }
            .sheet(item: $profileToInspect) { user in
                NavigationStack {
                    UserProfileDetailView(initialUser: user)
                        .environmentObject(vm)
                }
            }
            .sheet(isPresented: $showingStatusSheet) {
                liveSharingOptionsSheet
            }
        }
    }

    private var topFloatingControls: some View {
        HStack(spacing: 10) {
            HStack(spacing: 9) {
                Circle()
                    .fill(sharingEnabled ? ChatMePalette.onlineGreen : Color.secondary.opacity(0.5))
                    .frame(width: 10, height: 10)

                VStack(alignment: .leading, spacing: 1) {
                    Text(sharingEnabled ? "Partage GPS en direct actif" : "Position masquée")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    Text(!locCoordinator.myAddressText.isEmpty && sharingEnabled
                         ? locCoordinator.myAddressText
                         : "\(vm.friendsLocations.count) ami(s) visible(s)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Toggle("", isOn: $sharingEnabled)
                    .labelsHidden()
                    .tint(ChatMePalette.onlineGreen)
                    .onChange(of: sharingEnabled) { _, enabled in
                        if enabled {
                            locCoordinator.startLiveTracking()
                        } else {
                            locCoordinator.stopLiveTracking()
                        }
                        if let coord = locCoordinator.myCoordinate {
                            Task {
                                await vm.updateMyLocation(
                                    latitude: coord.latitude,
                                    longitude: coord.longitude,
                                    accuracy: locCoordinator.myAccuracy,
                                    label: enabled ? (statusPlaceLabel.isEmpty ? "En direct" : statusPlaceLabel) : "",
                                    sharingEnabled: enabled,
                                    liveDurationMinutes: enabled ? selectedDurationMinutes : 0,
                                    speedMps: locCoordinator.mySpeedMps,
                                    heading: locCoordinator.myHeading,
                                    addressText: locCoordinator.myAddressText
                                )
                            }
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

    private var liveSharingStatusStrip: some View {
        HStack(spacing: 8) {
            Button {
                showingStatusSheet = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "timer")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(ChatMePalette.electricBlue)
                    Text(durationButtonTitle)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    Text("·")
                    Text(statusPlaceLabel.isEmpty ? "Choisir un statut" : statusPlaceLabel)
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                }
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(.ultraThinMaterial))
            }
            .buttonStyle(.plain)

            Spacer()

            if locCoordinator.myAccuracy > 0 {
                Text("±\(Int(locCoordinator.myAccuracy.rounded()))m")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.ultraThinMaterial))
            }
        }
    }

    private var durationButtonTitle: String {
        switch selectedDurationMinutes {
        case 15: return "15 min"
        case 60: return "1 heure"
        case 480: return "8 heures"
        default: return "Continu"
        }
    }

    private var liveSharingOptionsSheet: some View {
        NavigationStack {
            Form {
                Section("Durée du partage en direct") {
                    Picker("Durée", selection: $selectedDurationMinutes) {
                        Text("Jusqu'à désactivation").tag(0)
                        Text("Pendant 15 minutes").tag(15)
                        Text("Pendant 1 heure").tag(60)
                        Text("Pendant 8 heures").tag(480)
                    }
                    .pickerStyle(.inline)
                }

                Section("Statut affiché sur votre bulle") {
                    TextField("Ex: En route, Au café…", text: $statusPlaceLabel)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(quickStatuses, id: \.self) { st in
                                Button {
                                    statusPlaceLabel = st
                                } label: {
                                    Text(st)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.14)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Options Position Live")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Appliquer") {
                        showingStatusSheet = false
                        if sharingEnabled, let coord = locCoordinator.myCoordinate {
                            Task {
                                await vm.updateMyLocation(
                                    latitude: coord.latitude,
                                    longitude: coord.longitude,
                                    accuracy: locCoordinator.myAccuracy,
                                    label: statusPlaceLabel.isEmpty ? "En direct" : statusPlaceLabel,
                                    sharingEnabled: true,
                                    liveDurationMinutes: selectedDurationMinutes,
                                    speedMps: locCoordinator.mySpeedMps,
                                    heading: locCoordinator.myHeading,
                                    addressText: locCoordinator.myAddressText
                                )
                            }
                        }
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.medium, .large])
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
                        Text("Activez le partage en direct ci-dessus pour permettre à vos amis de vous retrouver.")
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
                                            span: MKCoordinateSpan(latitudeDelta: 0.018, longitudeDelta: 0.018)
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
                                            .lineLimit(1)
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
        VStack(alignment: .leading, spacing: 12) {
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
                    if !pin.addressText.isEmpty {
                        Text(pin.addressText)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            .lineLimit(1)
                    }
                    Text(pin.label.isEmpty ? distanceAndTimeSubtitle(for: pin) : "\(pin.label) · \(distanceAndTimeSubtitle(for: pin))")
                        .font(.system(size: 12))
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

            HStack(spacing: 8) {
                Button {
                    Task {
                        if let conv = await vm.startDirectConversation(with: pin.user.id) {
                            vm.requestOpenConversation(conv.id, forceRefresh: false)
                        }
                    }
                } label: {
                    Label("Écrire", systemImage: "bubble.left.fill")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.brandGradient))
                        .foregroundStyle(.white)
                }

                Button {
                    let q = (pin.user.displayName).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Ami"
                    if let url = URL(string: "http://maps.apple.com/?daddr=\(pin.latitude),\(pin.longitude)&dirflg=d&q=\(q)") {
                        openURL(url)
                    }
                } label: {
                    Label("Itinéraire", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.electricBlue.opacity(0.16)))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }

                Button {
                    Task { await vm.startCall(with: pin.user, isVideo: false) }
                } label: {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 16, weight: .bold))
                        .padding(11)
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
        var parts: [String] = []
        if let myCoord = locCoordinator.myCoordinate {
            let meLoc = CLLocation(latitude: myCoord.latitude, longitude: myCoord.longitude)
            let peerLoc = CLLocation(latitude: pin.latitude, longitude: pin.longitude)
            let meters = meLoc.distance(from: peerLoc)
            let distLabel = meters < 1000
                ? "\(Int(meters.rounded())) m"
                : String(format: "%.1f km", meters / 1000.0)
            parts.append("À \(distLabel)")
        }
        if pin.speedMps > 1.1 {
            parts.append("\(Int((pin.speedMps * 3.6).rounded())) km/h")
        }
        if !timeStr.isEmpty {
            parts.append(timeStr)
        }
        return parts.isEmpty ? "@\(pin.user.handle)" : parts.joined(separator: " · ")
    }

    private func recenterCamera() {
        if let myCoord = locCoordinator.myCoordinate {
            withAnimation {
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: myCoord,
                        span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
                    )
                )
            }
        } else {
            locCoordinator.requestAndRefreshLocation(continuous: sharingEnabled)
            fitInitialRegion()
        }
    }

    private func fitInitialRegion() {
        if let myCoord = locCoordinator.myCoordinate {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: myCoord,
                    span: MKCoordinateSpan(latitudeDelta: 0.035, longitudeDelta: 0.035)
                )
            )
        } else if let first = vm.friendsLocations.first {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: first.latitude, longitude: first.longitude),
                    span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)
                )
            )
        }
    }
}

// MARK: - Feuille de Partage de Position en Direct dans une Discussion (`LiveLocationShareSheet`)

public struct LiveLocationShareSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject private var locCoordinator = ChatMeLocationCoordinator.shared

    public let conversationId: Int
    public let replyToId: Int?

    @State private var selectedLiveMinutes: Int = 60 // 0 = ponctuelle, 15, 60, 480
    @State private var customNote: String = ""
    @State private var previewCamera: MapCameraPosition = .automatic
    @State private var isSending: Bool = false

    public init(conversationId: Int, replyToId: Int? = nil) {
        self.conversationId = conversationId
        self.replyToId = replyToId
    }

    private var resolvedCoord: CLLocationCoordinate2D? {
        locCoordinator.myCoordinate
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ZStack(alignment: .bottomLeading) {
                        Map(position: $previewCamera) {
                            if let c = resolvedCoord {
                                MapCircle(center: c, radius: max(18, locCoordinator.myAccuracy))
                                    .foregroundStyle(ChatMePalette.electricBlue.opacity(0.18))
                                Annotation("Ma position", coordinate: c) {
                                    ChatMeAvatarView(
                                        name: vm.me.displayName,
                                        avatarUrl: vm.me.avatarUrl,
                                        colorHex: vm.me.avatarColor,
                                        size: 44,
                                        isOnline: true
                                    )
                                    .padding(3)
                                    .background(Circle().fill(Color.white))
                                    .shadow(radius: 6)
                                }
                            }
                        }
                        .frame(height: 210)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                        HStack(spacing: 8) {
                            Image(systemName: resolvedCoord != nil ? "location.fill" : "location.magnifyingglass")
                                .foregroundStyle(ChatMePalette.onlineGreen)
                            Text(resolvedCoord == nil
                                 ? "Acquisition du signal GPS de l'iPhone…"
                                 : (locCoordinator.myAddressText.isEmpty
                                    ? String(format: "%.5f, %.5f (±%dm)", resolvedCoord!.latitude, resolvedCoord!.longitude, Int(locCoordinator.myAccuracy))
                                    : locCoordinator.myAddressText))
                                .font(.system(size: 12.5, weight: .bold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(.ultraThinMaterial))
                        .padding(12)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Label("Mode de partage", systemImage: "dot.radiowaves.left.and.right")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)

                        ForEach([
                            (mins: 15, title: "Position en direct · 15 minutes", desc: "Idéal quand vous arrivez à un rendez-vous", icon: "figure.walk.motion"),
                            (mins: 60, title: "Position en direct · 1 heure", desc: "Se met à jour automatiquement pendant votre trajet", icon: "location.north.line.fill"),
                            (mins: 480, title: "Position en direct · 8 heures", desc: "Suivi continu longue durée avec arrêt à tout moment", icon: "clock.badge.checkmark.fill"),
                            (mins: 0, title: "Envoyer ma position actuelle fixe", desc: "Envoie uniquement le point GPS de cet instant", icon: "mappin.and.ellipse")
                        ], id: \.mins) { opt in
                            let selected = selectedLiveMinutes == opt.mins
                            Button {
                                ChatMeHaptics.light()
                                selectedLiveMinutes = opt.mins
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: opt.icon)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(selected ? .white : ChatMePalette.electricBlue)
                                        .frame(width: 38, height: 38)
                                        .background(
                                            Circle().fill(selected ? ChatMePalette.electricBlue : ChatMePalette.electricBlue.opacity(0.13))
                                        )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(opt.title)
                                            .font(.system(size: 14.5, weight: .bold))
                                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                        Text(opt.desc)
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(selected ? ChatMePalette.electricBlue : .secondary.opacity(0.5))
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                                .stroke(selected ? ChatMePalette.electricBlue : Color.primary.opacity(0.08), lineWidth: 1.5)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Label("Note facultative", systemImage: "text.bubble")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                        TextField("Ex : J'arrive dans 5 min, entrée principale…", text: $customNote)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(ChatMePalette.cardBackground(for: colorScheme))
                            )
                    }

                    Button {
                        guard let coord = resolvedCoord, !isSending else {
                            locCoordinator.startLiveTracking()
                            vm.showToast("Autorisez la localisation pour envoyer votre position GPS réelle.")
                            return
                        }
                        isSending = true
                        let label: String = {
                            let clean = customNote.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !clean.isEmpty { return clean }
                            if selectedLiveMinutes > 0 {
                                return selectedLiveMinutes >= 60
                                    ? "Position en direct (\(selectedLiveMinutes / 60) h)"
                                    : "Position en direct (\(selectedLiveMinutes) min)"
                            }
                            return locCoordinator.myAddressText.isEmpty ? "Position actuelle partagée" : locCoordinator.myAddressText
                        }()

                        if selectedLiveMinutes > 0 {
                            locCoordinator.startLiveTracking()
                        }

                        Task {
                            await vm.sendLocation(
                                latitude: coord.latitude,
                                longitude: coord.longitude,
                                label: label,
                                addressText: locCoordinator.myAddressText,
                                liveDurationMinutes: selectedLiveMinutes > 0 ? selectedLiveMinutes : nil,
                                speedMps: locCoordinator.mySpeedMps,
                                heading: locCoordinator.myHeading,
                                accuracy: locCoordinator.myAccuracy,
                                replyToId: replyToId,
                                in: conversationId
                            )
                            isSending = false
                            dismiss()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if isSending {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: selectedLiveMinutes > 0 ? "location.fill.viewfinder" : "paperplane.fill")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            Text(selectedLiveMinutes > 0 ? "Démarrer le partage en direct" : "Envoyer ma position")
                                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(resolvedCoord == nil ? AnyShapeStyle(Color.gray.opacity(0.45)) : AnyShapeStyle(ChatMePalette.brandGradient))
                        )
                    }
                    .disabled(isSending)
                }
                .padding(16)
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle("Partager ma position")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
            .onAppear {
                locCoordinator.startLiveTracking()
                if let c = locCoordinator.myCoordinate {
                    previewCamera = .region(
                        MKCoordinateRegion(
                            center: c,
                            span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
                        )
                    )
                }
            }
            .onChange(of: locCoordinator.myCoordinate?.latitude) { _, _ in
                if let c = locCoordinator.myCoordinate {
                    withAnimation {
                        previewCamera = .region(
                            MKCoordinateRegion(
                                center: c,
                                span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
                            )
                        )
                    }
                }
            }
        }
    }
}
