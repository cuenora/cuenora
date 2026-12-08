import CuenoraShared
import SwiftUI

struct AuthenticationForm: View {
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var focus: Field?
    @State private var email = ""
    @State private var password = ""
    @State private var registering = false
    @State private var showValidation = true

    let state: AuthState
    let isSubmitting: Bool
    let submit: (String, String, Bool) -> Void

    private enum Field { case email, password }

    var body: some View {
        let theme = CuenoraTheme(colorScheme)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 24) {
                    Image("AuthWordmark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 156)
                        .accessibilityLabel("Cuenora")
                        .accessibilityIdentifier("auth.brand")

                    Text(registering ? "Create account" : "Sign in")
                        .font(CuenoraType.heading)
                        .foregroundStyle(theme.text)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("auth.title")
                }

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        label("Email", theme: theme)
                        TextField("Email", text: $email, prompt: Text(verbatim: "name@example.com"))
                            .textContentType(.username)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .privacySensitive()
                            .focused($focus, equals: .email)
                            .submitLabel(.next)
                            .onSubmit { focus = .password }
                            .accessibilityIdentifier("auth.email")
                            .modifier(AuthInputStyle(theme: theme, isFocused: focus == .email))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        label("Password", theme: theme)
                        SecureField("Password", text: $password, prompt: Text("Enter your password"))
                            // The iOS 26.5 SwiftUI new-password hint dropped typed characters.
                            .textContentType(registering ? nil : .password)
                            .privacySensitive()
                            .focused($focus, equals: .password)
                            .submitLabel(.go)
                            .onSubmit(send)
                            .accessibilityIdentifier("auth.password")
                            .modifier(AuthInputStyle(theme: theme, isFocused: focus == .password))
                        if registering {
                            Text("Use 15–128 characters.")
                                .font(.footnote)
                                .foregroundStyle(theme.secondaryText)
                        }
                    }
                }
                .disabled(isSubmitting)

                if showValidation && !state.issues.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        if state.issues.contains(where: { $0.field == "email" }) {
                            Text("Enter a valid email address.")
                        }
                        if state.issues.contains(where: { $0.field == "password" }) {
                            Text(registering ? "Choose a password with 15–128 characters." : "Check the password length and characters.")
                        }
                    }
                    .foregroundStyle(theme.secondaryText)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("auth.validation")
                }

                if let notice = noticeText {
                    Text(notice)
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityIdentifier("auth.notice")
                }

                Button(action: send) {
                    Text(registering ? "Create account" : "Sign in")
                        .foregroundStyle(theme.actionText)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.actionFill)
                .accessibilityIdentifier("auth.submit")
                .disabled(isSubmitting)

                Button(registering ? "Back to sign in" : "Create an account") {
                    registering.toggle()
                    password = ""
                    showValidation = false
                }
                .accessibilityIdentifier("auth.switchMode")
                .disabled(isSubmitting)

                if isSubmitting { ProgressView() }
            }
            .padding(24)
            .frame(maxWidth: 480, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(theme.canvas.ignoresSafeArea())
        .tint(theme.accent)
    }

    private func label(_ title: LocalizedStringKey, theme: CuenoraTheme) -> some View {
        Text(title)
            .font(CuenoraType.body)
            .foregroundStyle(theme.text)
            .accessibilityHidden(true)
    }

    private func send() {
        guard !isSubmitting else { return }
        let submittedEmail = email
        let submittedPassword = password
        showValidation = true
        submit(submittedEmail, submittedPassword, registering)
        focus = nil
        password = ""
    }

    private var noticeText: LocalizedStringKey? {
        switch state.notice {
        case .registrationaccepted: "If registration can proceed, check your email for next steps."
        case .invalidcredentials: "Email or password is incorrect."
        case .ratelimited: "Too many attempts. Try again later."
        case .networkunavailable: "Couldn’t connect. Check your connection and try again."
        case .serviceunavailable: "The service is temporarily unavailable. Try again later."
        case .sessionexpired: "Your session expired. Sign in again."
        case .sessionuncertain: "Your session couldn’t be restored safely. Sign in again."
        case .storageunavailable: "Secure storage is unavailable."
        case .remotelogoutunconfirmed: "Signed out on this device. Server sign-out was not confirmed."
        default: nil
        }
    }
}

private struct AuthInputStyle: ViewModifier {
    let theme: CuenoraTheme
    let isFocused: Bool

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .foregroundStyle(theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 48)
            .background {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(theme.controlBorder, lineWidth: isFocused ? 2 : 1)
            }
    }
}
