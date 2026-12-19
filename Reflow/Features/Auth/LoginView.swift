import SwiftData
import SwiftUI

struct LoginView: View {
    @Environment(\.modelContext) private var context
    @Environment(AuthService.self) private var auth

    @State private var email = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var showSignUp = false

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    hero
                    loginCard
                    Label("紀錄只保存在你的裝置上。", systemImage: "lock.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.textTertiary)
                }
                .padding(.horizontal, 24)
                .padding(.top, 36)
                .padding(.bottom, 36)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .sheet(isPresented: $showSignUp) {
            SignUpView()
        }
    }

    private var hero: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Palette.accent)
                    .frame(width: 86, height: 86)
                Image(systemName: "timer")
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(Palette.onAccent)
            }

            VStack(spacing: 6) {
                Text(verbatim: "Reflow")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)
                Text("被打斷，也能 90 秒回神。")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                Text("專注計時 · 今日任務 · 注意力統計")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.textTertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, 10)
    }

    private var loginCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("登入")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)
                Text("歡迎回來，把注意力放回你手上。")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
            }

            VStack(spacing: 12) {
                AuthField(icon: "envelope.fill", title: "電子郵件", text: $email)
                    .textContentType(.username)
                    .keyboardType(.emailAddress)

                AuthField(icon: "lock.fill", title: "密碼", text: $password, isSecure: true)
                    .textContentType(.password)
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.coral)
                    .transition(.opacity)
            }

            Button {
                signIn()
            } label: {
                Text("登入")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!canSubmit)
            .opacity(canSubmit ? 1 : 0.5)

            HStack(spacing: 4) {
                Text("還沒有帳號？")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                Button("建立帳號") { showSignUp = true }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.accent)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
        }
        .card(padding: 22, corner: 24)
    }

    private var canSubmit: Bool {
        !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty
    }

    private func signIn() {
        errorMessage = nil
        do {
            try auth.signIn(email: email, password: password, context: context)
        } catch {
            withAnimation { errorMessage = error.localizedDescription }
        }
    }
}

/// 登入與註冊共用的輸入框。
struct AuthField: View {
    let icon: String
    let title: LocalizedStringKey
    @Binding var text: String
    var isSecure = false

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .frame(width: 22)

            Group {
                if isSecure {
                    SecureField(title, text: $text)
                } else {
                    TextField(title, text: $text)
                }
            }
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(Palette.textPrimary)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .textContentType(.none)
        }
        .fieldStyle()
    }
}

struct SignUpView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AuthService.self) private var auth

    @State private var displayName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Palette.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        VStack(spacing: 9) {
                            ZStack {
                                Circle()
                                    .fill(Palette.accentSoft)
                                    .frame(width: 64, height: 64)
                                Image(systemName: "person.badge.plus")
                                    .font(.system(size: 26, weight: .semibold))
                                    .foregroundStyle(Palette.accent)
                            }
                            Text("建立你的專注帳號")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(Palette.textPrimary)
                            Text("所有紀錄都留在這台裝置，不需要連線。")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Palette.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 8)

                        VStack(spacing: 12) {
                            AuthField(icon: "person.fill", title: "顯示名稱", text: $displayName)
                            AuthField(icon: "envelope.fill", title: "電子郵件", text: $email)
                                .keyboardType(.emailAddress)
                            AuthField(icon: "lock.fill", title: "密碼（至少 6 個字元）", text: $password, isSecure: true)
                            AuthField(icon: "lock.rotation", title: "再次輸入密碼", text: $confirmPassword, isSecure: true)

                            if let errorMessage {
                                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Palette.coral)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            Button {
                                signUp()
                            } label: {
                                Text("建立帳號")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(email.isEmpty || password.isEmpty)
                            .opacity(email.isEmpty || password.isEmpty ? 0.5 : 1)
                            .padding(.top, 2)
                        }
                        .card(padding: 18, corner: 22)
                    }
                    .padding(20)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("註冊")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
        .presentationBackground(Palette.background)
    }

    private func signUp() {
        errorMessage = nil
        guard password == confirmPassword else {
            errorMessage = String(localized: "兩次輸入的密碼不一致。")
            return
        }
        do {
            try auth.signUp(email: email, password: password, displayName: displayName, context: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
