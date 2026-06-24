import SwiftUI

protocol Widget: AnyObject, Identifiable<WidgetID> {
    var id: WidgetID { get }
    var preferredOrder: Int { get }
    var supportsExpandedPresentation: Bool { get }

    /// Called once on registration. Subscribe to EventBus here.
    /// Every subscription started in activate() MUST be cancelled in deactivate().
    func activate()

    /// Called on disable/removal. MUST cancel all EventBus subscriptions and async tasks
    /// started in activate(). Failing to do so is a memory leak (Boring Notch bug class).
    func deactivate()
}
