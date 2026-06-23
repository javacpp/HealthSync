import Foundation
import GoogleSignIn
import UIKit

@MainActor
@Observable
class GoogleAuthManager {
    // MARK: - Published State

    var isSignedIn: Bool = false
    var userEmail: String = ""
    var userName: String = ""
    var userProfileImageURL: URL? = nil

    // MARK: - Private

    private let scopes = Config.googleScopes

    init() {
        restorePreviousSignIn()
    }

    // MARK: - Public Methods

    func signIn() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            return
        }

        let config = GIDConfiguration(clientID: Config.googleClientID)
        GIDSignIn.sharedInstance.configuration = config

        GIDSignIn.sharedInstance.signIn(
            withPresenting: rootViewController,
            hint: nil,
            additionalScopes: scopes
        ) { [weak self] result, error in
            guard let self = self else { return }
            if let error = error {
                print("Google Sign-In error: \(error.localizedDescription)")
                return
            }
            guard let user = result?.user else { return }
            self.updateUserState(from: user)
        }
    }

    func signOut() {
        GIDSignIn.sharedInstance.signOut()
        isSignedIn = false
        userEmail = ""
        userName = ""
        userProfileImageURL = nil
    }

    /// Gets a valid access token, refreshing if needed.
    func getAccessToken() async -> String? {
        guard let currentUser = GIDSignIn.sharedInstance.currentUser else { return nil }

        do {
            let user = try await currentUser.refreshTokensIfNeeded()
            return user.accessToken.tokenString
        } catch {
            print("Token refresh failed: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - Private Methods

    private func restorePreviousSignIn() {
        GIDSignIn.sharedInstance.restorePreviousSignIn { [weak self] user, error in
            guard let self = self else { return }
            if let user = user {
                let grantedScopes = user.grantedScopes ?? []
                let hasAllScopes = self.scopes.allSatisfy { scope in
                    grantedScopes.contains(scope)
                }
                if hasAllScopes {
                    self.updateUserState(from: user)
                }
            }
        }
    }

    private func updateUserState(from user: GIDGoogleUser) {
        isSignedIn = true
        userEmail = user.profile?.email ?? ""
        userName = user.profile?.name ?? ""
        if let imageURL = user.profile?.imageURL(withDimension: 80) {
            userProfileImageURL = imageURL
        }
    }
}
