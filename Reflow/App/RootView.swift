import SwiftUI

struct RootView: View {
    @Environment(AuthService.self) private var auth
    @State private var didHandleLaunchArguments = false

    private var arguments: [String] { ProcessInfo.processInfo.arguments }

    var body: some View {
        ZStack {
            Palette.background
                .ignoresSafeArea()

            if let email = auth.currentUserEmail {
                MainTabView(ownerEmail: email)
                    .transition(.opacity)
            } else {
                LoginView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: auth.currentUserEmail)
        .onAppear {
            handleLaunchArguments()
        }
    }

    private func handleLaunchArguments() {
        guard !didHandleLaunchArguments else { return }
        didHandleLaunchArguments = true

        if arguments.contains("-signout") {
            auth.signOut()
        }
    }
}
