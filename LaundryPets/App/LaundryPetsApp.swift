import SwiftUI

@main
struct LaundryPetsApp: App {
    @UIApplicationDelegateAdaptor(NotificationAppDelegate.self) private var appDelegate
    @State private var bootstrapState: BootstrapState
    @Environment(\.scenePhase) private var scenePhase

    init() {
        LaundryTheme.configureUIKitAppearance()
        do {
            _bootstrapState = State(initialValue: .ready(try AppBootstrap.makeModel()))
        } catch {
            _bootstrapState = State(initialValue: .failed(error.localizedDescription))
        }
    }

    var body: some Scene {
        WindowGroup {
            switch bootstrapState {
            case let .ready(model):
                AppRootView(model: model)
                    .task {
                        await model.bootstrap()
                    }
                    .task {
                        for await response in appDelegate.inbox.responses {
                            await model.handleNotification(
                                payload: response.payload,
                                action: response.action
                            )
                        }
                    }
                    .onReceive(
                        NotificationCenter.default.publisher(
                            for: UIApplication.significantTimeChangeNotification
                        )
                    ) { _ in
                        Task { await model.refresh() }
                    }
                    .onChange(of: scenePhase) { _, phase in
                        guard phase == .active else { return }
                        Task { await model.refresh() }
                    }
            case let .failed(message):
                RecoveryStateView(
                    title: "Laundry Pets couldn’t open",
                    verbatimMessage: message,
                    retry: retryBootstrap
                )
            }
        }
    }

    private func retryBootstrap() {
        do {
            bootstrapState = .ready(try AppBootstrap.makeModel())
        } catch {
            bootstrapState = .failed(error.localizedDescription)
        }
    }
}

private enum BootstrapState {
    case ready(AppModel)
    case failed(String)
}
