import SwiftUI

struct LoadingStateView: View {
    var body: some View {
        VStack(spacing: 20) {
            ProgressView()
                .controlSize(.large)
            Text("Getting your laundry companions ready…")
                .font(.body)
                .foregroundStyle(LaundryTheme.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Getting your laundry companions ready")
    }
}

struct RecoveryStateView: View {
    let title: LocalizedStringKey
    let message: Text
    let retry: () -> Void
    let secondaryActionTitle: LocalizedStringKey?
    let secondaryAction: (() -> Void)?

    init(
        title: LocalizedStringKey,
        message: LocalizedStringKey,
        retry: @escaping () -> Void,
        secondaryActionTitle: LocalizedStringKey? = nil,
        secondaryAction: (() -> Void)? = nil
    ) {
        self.title = title
        self.message = Text(message)
        self.retry = retry
        self.secondaryActionTitle = secondaryActionTitle
        self.secondaryAction = secondaryAction
    }

    init(
        title: LocalizedStringKey,
        verbatimMessage: String,
        retry: @escaping () -> Void,
        secondaryActionTitle: LocalizedStringKey? = nil,
        secondaryAction: (() -> Void)? = nil
    ) {
        self.title = title
        message = Text(verbatim: verbatimMessage)
        self.retry = retry
        self.secondaryActionTitle = secondaryActionTitle
        self.secondaryAction = secondaryAction
    }

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: "arrow.clockwise.heart")
        } description: {
            message
                .foregroundStyle(LaundryTheme.secondaryInk)
        } actions: {
            VStack(spacing: 12) {
                Button("Try Again", action: retry)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                if let secondaryActionTitle, let secondaryAction {
                    Button(secondaryActionTitle, action: secondaryAction)
                        .buttonStyle(.bordered)
                }
            }
        }
    }
}
