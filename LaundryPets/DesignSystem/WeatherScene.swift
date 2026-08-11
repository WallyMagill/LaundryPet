import SwiftUI

enum WeatherConditions: Sendable, Equatable, Hashable {
    case clear
    case breezy
    case overcast
    case night
}

struct WeatherScene<Content: View>: View {
    let conditions: WeatherConditions
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        conditions: WeatherConditions,
        @ViewBuilder content: () -> Content
    ) {
        self.conditions = conditions
        self.content = content()
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                weatherBackdrop(in: proxy)
                    .id(conditions)
                    .transition(weatherTransition)

                content
                    .padding(.top, proxy.size.height * 0.08)
            }
            .animation(weatherAnimation, value: conditions)
            .clipped()
        }
        .accessibilityElement(children: .contain)
    }

    private func weatherBackdrop(in proxy: GeometryProxy) -> some View {
        ZStack {
            backgroundColor

            Image("TextileHabitat")
                .resizable(resizingMode: .tile)
                .opacity(0.16)
                .accessibilityHidden(true)

            Circle()
                .fill(LaundryTheme.sun)
                .frame(width: proxy.size.width * 0.22)
                .position(
                    x: proxy.size.width * 0.78,
                    y: proxy.size.height * 0.22
                )
                .opacity(sunOpacity)

            CloudCluster()
                .fill(LaundryTheme.cloud)
                .frame(width: proxy.size.width * 0.3, height: proxy.size.height * 0.12)
                .position(
                    x: proxy.size.width * 0.2,
                    y: proxy.size.height * 0.28
                )
                .opacity(cloudOpacity)

            CloudCluster()
                .fill(LaundryTheme.cloud)
                .frame(width: proxy.size.width * 0.22, height: proxy.size.height * 0.09)
                .position(
                    x: proxy.size.width * 0.86,
                    y: proxy.size.height * 0.48
                )
                .opacity(cloudOpacity * 0.8)
        }
    }

    private var weatherTransition: AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .opacity.combined(with: .scale(scale: 0.985, anchor: .bottom))
    }

    private var weatherAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .easeOut(duration: 0.42)
    }

    private var backgroundColor: Color {
        switch conditions {
        case .clear, .breezy:
            LaundryTheme.sky
        case .overcast:
            LaundryTheme.deepSky.opacity(0.9)
        case .night:
            LaundryTheme.deepSky
        }
    }

    private var cloudOpacity: Double {
        switch conditions {
        case .clear:
            0.5
        case .breezy:
            0.72
        case .overcast:
            1
        case .night:
            0.46
        }
    }

    private var sunOpacity: Double {
        switch conditions {
        case .clear:
            1
        case .breezy:
            0.88
        case .overcast:
            0.46
        case .night:
            0.55
        }
    }
}

private struct CloudCluster: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addEllipse(
            in: CGRect(
                x: rect.minX,
                y: rect.midY - rect.height * 0.12,
                width: rect.width * 0.5,
                height: rect.height * 0.52
            )
        )
        path.addEllipse(
            in: CGRect(
                x: rect.minX + rect.width * 0.24,
                y: rect.minY,
                width: rect.width * 0.5,
                height: rect.height * 0.82
            )
        )
        path.addEllipse(
            in: CGRect(
                x: rect.minX + rect.width * 0.52,
                y: rect.midY - rect.height * 0.08,
                width: rect.width * 0.45,
                height: rect.height * 0.48
            )
        )
        path.addRoundedRect(
            in: CGRect(
                x: rect.minX + rect.width * 0.08,
                y: rect.midY,
                width: rect.width * 0.84,
                height: rect.height * 0.32
            ),
            cornerSize: CGSize(width: rect.height * 0.16, height: rect.height * 0.16)
        )
        return path
    }
}
