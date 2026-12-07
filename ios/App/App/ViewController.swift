import UIKit
import Capacitor

/// Bridge view controller for ShiftPay Check. Registers the app-local
/// ShiftPayBridgePlugin plugin before the page loads.
class ViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(ShiftPayBridgePlugin())
    }
}
