import UIKit

/// Opens the system share sheet over whatever is on screen, for ⋯ › Share Groceries.
@MainActor
enum GroceriesShareSheet {
    static func present(_ text: String) {
        guard let windowScene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
              let rootViewController = windowScene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            return
        }

        var topController = rootViewController
        while let presented = topController.presentedViewController {
            topController = presented
        }

        let activityController = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        if let popover = activityController.popoverPresentationController {
            let viewBounds = topController.view.bounds
            popover.sourceView = topController.view
            popover.sourceRect = CGRect(x: viewBounds.midX, y: viewBounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        topController.present(activityController, animated: true)
    }
}
