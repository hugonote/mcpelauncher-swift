import SwiftUI

struct GoogleLoginSheet: View {
    @ObservedObject var model: LauncherViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var accountIdentifier = ""
    @State private var capturedUserID = ""
    @State private var capturedOAuthToken = ""
    @State private var consentAccepted = false
    @State private var setupFinished = false
    @State private var isCompleting = false
    @State private var completionFailed = false
    @State private var settleTask: Task<Void, Never>?
    @State private var completionTask: Task<Void, Never>?
    @State private var loadFailure: String?
    @State private var webViewGeneration = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Google Play Sign In")
                    .font(.title2)
                    .fontWeight(.semibold)
                if isCompleting {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Signing In")
                }
                Spacer()
                Button {
                    cancelLogin()
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .minimumHitSize()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .labeledHelp("Cancel")
            }

            WebLoginView { token, userID in
                capturedUserID = userID
                capturedOAuthToken = token
                completionFailed = false
                completeIfReady()
            } onAccountIdentifier: { identifier in
                accountIdentifier = identifier
                completionFailed = false
                completeIfReady()
            } onConsentAccepted: {
                consentAccepted = true
                completionFailed = false
                completeAfterGoogleSettles()
            } onSetupFinished: {
                setupFinished = true
                completionFailed = false
                completeAfterGoogleSettles()
            } onLoadFailed: {
                loadFailure = $0
            }
            .id(webViewGeneration)
            .frame(minWidth: 520, minHeight: 560)
            .overlay {
                if let loadFailure {
                    ContentUnavailableView {
                        Label("Could Not Load Google Sign In", systemImage: "network.slash")
                    } description: {
                        Text(loadFailure)
                    } actions: {
                        Button("Retry", action: reloadSignInPage)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.background)
                }
            }

            if let loginStatusMessage {
                HStack {
                    Text(loginStatusMessage)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if completionFailed {
                        Button("Retry") {
                            completionFailed = false
                            completeAfterGoogleSettles()
                        }
                        .launcherProminentButtonStyle()
                    }
                }
            }
        }
        .padding(20)
        .onDisappear {
            cancelLogin()
        }
    }

    private var loginStatusMessage: String? {
        if isCompleting {
            return nil
        }
        if completionFailed {
            return model.errorText ?? "Could not complete Google sign in."
        }
        if capturedOAuthToken.isEmpty {
            return nil
        }
        if accountIdentifier.isEmpty {
            return "Waiting for Google account details"
        }
        if consentAccepted || setupFinished {
            return "Finishing Google sign in"
        }
        return "Click I agree in the Google prompt."
    }

    private func completeAfterGoogleSettles() {
        settleTask?.cancel()
        settleTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else {
                return
            }
            completeIfReady()
        }
    }

    private func completeIfReady() {
        guard !isCompleting,
              !completionFailed,
              !capturedOAuthToken.isEmpty,
              !accountIdentifier.isEmpty,
              consentAccepted || setupFinished else {
            return
        }
        isCompleting = true
        settleTask?.cancel()
        settleTask = nil
        completionTask = Task { @MainActor in
            let succeeded = await model.completeLogin(
                email: accountIdentifier,
                userID: capturedUserID,
                oauthToken: capturedOAuthToken
            )
            guard !Task.isCancelled else {
                return
            }
            completionTask = nil
            isCompleting = false
            if succeeded {
                dismiss()
            } else {
                completionFailed = true
            }
        }
    }

    private func reloadSignInPage() {
        cancelLogin()
        capturedUserID = ""
        capturedOAuthToken = ""
        accountIdentifier = ""
        consentAccepted = false
        setupFinished = false
        loadFailure = nil
        webViewGeneration += 1
    }

    private func cancelLogin() {
        settleTask?.cancel()
        settleTask = nil
        completionTask?.cancel()
        completionTask = nil
        isCompleting = false
        completionFailed = false
    }
}
