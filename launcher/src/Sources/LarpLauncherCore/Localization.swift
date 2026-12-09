import Foundation

/// Supported launcher UI languages (Simplified Chinese default, switchable to English live).
public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case zhHans = "zh-Hans"
    case en = "en"

    public var displayName: String {
        switch self {
        case .zhHans: return "简体中文"
        case .en: return "English"
        }
    }
}

/// Lightweight bilingual string lookup without relying on Xcode `.xcstrings` compilation.
public enum L10n {
    public static func t(_ zh: String, _ en: String, lang: AppLanguage) -> String {
        lang == .zhHans ? zh : en
    }

    public static func formatBytes(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(min(bytes, UInt64(Int64.max))))
    }
}
