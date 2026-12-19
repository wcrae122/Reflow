import CryptoKit
import Foundation
import Observation
import SwiftData

enum AuthError: LocalizedError {
    case emptyFields
    case invalidEmail
    case passwordTooShort
    case emailTaken
    case userNotFound
    case wrongPassword

    var errorDescription: String? {
        switch self {
        case .emptyFields: String(localized: "請填寫所有欄位。")
        case .invalidEmail: String(localized: "電子郵件格式不正確。")
        case .passwordTooShort: String(localized: "密碼至少需要 6 個字元。")
        case .emailTaken: String(localized: "這個電子郵件已經註冊過了。")
        case .userNotFound: String(localized: "找不到這個帳號，請先註冊。")
        case .wrongPassword: String(localized: "密碼不正確，請再試一次。")
        }
    }
}

/// 本機帳號系統。密碼以隨機鹽 + SHA-256 雜湊儲存。
/// 登入狀態只留在記憶體，每次重新開啟 App 都會回到登入畫面；帳號與紀錄本身仍保存在 SwiftData。
@MainActor
@Observable
final class AuthService {
    private(set) var currentUserEmail: String?
    private(set) var displayName: String = ""

    /// 舊版曾把登入狀態寫進 UserDefaults，啟動時順手清掉，避免自動登入。
    private let legacySessionKey = "reflow.session.email"
    private let legacyNameKey = "reflow.session.name"

    var isSignedIn: Bool { currentUserEmail != nil }

    init() {
        UserDefaults.standard.removeObject(forKey: legacySessionKey)
        UserDefaults.standard.removeObject(forKey: legacyNameKey)
    }

    func signUp(email: String, password: String, displayName: String, context: ModelContext) throws {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        try validate(email: email, password: password)

        let descriptor = FetchDescriptor<AppUser>(predicate: #Predicate { $0.email == email })
        if try !context.fetch(descriptor).isEmpty {
            throw AuthError.emailTaken
        }

        let salt = Self.makeSalt()
        let user = AppUser(
            email: email,
            displayName: displayName.isEmpty ? email : displayName,
            passwordHash: Self.hash(password: password, salt: salt),
            salt: salt
        )
        context.insert(user)
        try context.save()
        startSession(email: email, name: user.displayName)
    }

    func signIn(email: String, password: String, context: ModelContext) throws {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !email.isEmpty, !password.isEmpty else { throw AuthError.emptyFields }
        guard email.contains("@"), email.contains(".") else { throw AuthError.invalidEmail }

        let descriptor = FetchDescriptor<AppUser>(predicate: #Predicate { $0.email == email })
        guard let user = try context.fetch(descriptor).first else {
            throw AuthError.userNotFound
        }
        guard Self.hash(password: password, salt: user.salt) == user.passwordHash else {
            throw AuthError.wrongPassword
        }
        startSession(email: user.email, name: user.displayName)
    }

    func signOut() {
        currentUserEmail = nil
        displayName = ""
    }

    private func startSession(email: String, name: String) {
        currentUserEmail = email
        displayName = name
    }

    private func validate(email: String, password: String) throws {
        guard !email.isEmpty, !password.isEmpty else { throw AuthError.emptyFields }
        guard email.contains("@"), email.contains(".") else { throw AuthError.invalidEmail }
        guard password.count >= 6 else { throw AuthError.passwordTooShort }
    }

    private static func makeSalt() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
    }

    private static func hash(password: String, salt: String) -> String {
        let digest = SHA256.hash(data: Data((salt + password).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
