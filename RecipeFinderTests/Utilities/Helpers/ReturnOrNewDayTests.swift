import Foundation
import SwiftUI
import Testing
import UIKit
@testable import RecipeFinder

/// `onReturnOrNewDay` in a real window: only SwiftUI can say whether it hears the scene and the day.
@MainActor
@Suite("Back to the front, or a new day")
struct ReturnOrNewDayTests {
    @MainActor @Observable
    final class Screen {
        var phase: ScenePhase = .background
        @ObservationIgnored var looks = 0
        /// The phase the view last drew with, so a test knows a change has reached it.
        @ObservationIgnored var drawn: ScenePhase?
    }

    private struct Host: View {
        let screen: Screen
        let center: NotificationCenter

        var body: some View {
            Color.clear
                .onReturnOrNewDay(center: center) { screen.looks += 1 }
                .environment(\.scenePhase, screen.phase)
                .onChange(of: screen.phase, initial: true) { screen.drawn = screen.phase }
        }
    }

    private func show(_ screen: Screen, center: NotificationCenter) async throws -> UIWindow {
        var scene: UIWindowScene?
        try await wait {
            scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            return scene != nil
        }
        let window = UIWindow(windowScene: try #require(scene))
        window.rootViewController = UIHostingController(rootView: Host(screen: screen, center: center))
        window.isHidden = false
        try await wait { screen.drawn == .background }
        return window
    }

    /// Up to 30 s, for a slow CI host.
    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<1500 where !isDone() { try await Task.sleep(for: .milliseconds(20)) }
        #expect(isDone())
    }

    @Test("Looks again each time the app comes to the front, not on first showing or on leaving")
    func looksAgainOnReturn() async throws {
        let screen = Screen()
        let window = try await show(screen, center: NotificationCenter())
        defer { window.isHidden = true }
        #expect(screen.looks == 0)

        for (phase, looks) in [(ScenePhase.active, 1), (.inactive, 1), (.background, 1), (.active, 2)] {
            screen.phase = phase
            try await wait { screen.drawn == phase && screen.looks >= looks }
            #expect(screen.looks == looks)
        }
    }

    @Test("Looks again when the day changes while the app is open")
    func looksAgainOnANewDay() async throws {
        let screen = Screen(), center = NotificationCenter()
        let window = try await show(screen, center: center)
        defer { window.isHidden = true }

        // Posted until heard: the view starts listening a moment after it shows.
        try await wait {
            center.post(name: .NSCalendarDayChanged, object: nil)
            return screen.looks > 0
        }
    }
}
