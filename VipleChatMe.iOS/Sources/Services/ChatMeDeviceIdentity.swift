import Foundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Identité Matérielle & App Group Partagé Viple Network (`ChatMeDeviceIdentity.swift` • Swift 6)

public enum ChatMeDeviceIdentity {
    public static let appHeaderName = "VipleChatMe"
    public static let bundleIdentifier = "com.viplenetwork.chatme"
    public static let clientMarketingVersion = "2026.12.5"
    public static let sharedSuiteName = "group.com.viplenetwork.shared"
    public static let secondaryLivriaSuiteName = "group.store.livria.shared"

    private static let persistedDeviceIdKey = "viple.chatme.persisted.deviceId.v1"

    @MainActor
    public static func resolvedDeviceId() -> String {
        if let saved = UserDefaults.standard.string(forKey: persistedDeviceIdKey), saved.count >= 8 {
            return saved
        }
        #if canImport(UIKit)
        if let vendor = UIDevice.current.identifierForVendor?.uuidString.lowercased(), !vendor.isEmpty {
            UserDefaults.standard.set(vendor, forKey: persistedDeviceIdKey)
            return vendor
        }
        #endif
        let generated = UUID().uuidString.lowercased()
        UserDefaults.standard.set(generated, forKey: persistedDeviceIdKey)
        return generated
    }

    public static func hardwareModelCode() -> String {
        var sysinfo = utsname()
        uname(&sysinfo)
        let mirror = Mirror(reflecting: sysinfo.machine)
        let code = mirror.children.reduce(into: "") { acc, elem in
            guard let v = elem.value as? Int8, v != 0 else { return }
            acc.append(Character(UnicodeScalar(UInt8(v))))
        }
        return code.isEmpty ? "iPhone" : code
    }

    @MainActor
    public static func commercialModelName() -> String {
        #if canImport(UIKit)
        return UIDevice.current.name
        #else
        return "iPhone"
        #endif
    }

    @MainActor
    public static func osVersionString() -> String {
        #if canImport(UIKit)
        return "iOS \(UIDevice.current.systemVersion)"
        #else
        return "iOS 18"
        #endif
    }

    public static func httpHeaderSafe(_ raw: String) -> String {
        let ascii = raw.folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
        let filtered = ascii.unicodeScalars.filter { $0.value >= 32 && $0.value <= 126 }
        return String(String.UnicodeScalarView(filtered))
    }
}
