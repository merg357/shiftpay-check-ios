import Foundation
import UIKit
import WebKit
import Capacitor

/// ShiftPayBridgePlugin — iOS counterpart of the Android shell's export surface for
/// ShiftPay Check: the shipped web core optionally calls
/// `AndroidBridge.shareText(title, text)`, `AndroidBridge.saveTextFile(name,
/// content)` and `AndroidBridge.printDoc()`, each behind a feature check
/// with an in-page fallback. A document-start user script defines
/// `window.AndroidBridge` with those exact names; share/save present the
/// iOS share sheet, print presents the system print panel for the page.
@objc(ShiftPayBridgePlugin)
public class ShiftPayBridgePlugin: CAPPlugin, CAPBridgedPlugin {

    public let identifier = "ShiftPayBridgePlugin"
    public let jsName = "ShiftPayBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "shareText", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveTextFile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "printDoc", returnType: CAPPluginReturnPromise)
    ]

    private static let shimJS = #"""
(function(){
  if (window.AndroidBridge) return;
  function plugin(){ return window.Capacitor && window.Capacitor.Plugins && window.Capacitor.Plugins.ShiftPayBridge; }
  function callNative(name, opts){ var p = plugin(); if (p && p[name]) { try { var r = p[name](opts || {}); if (r && r.catch) r.catch(function(){}); } catch(e){} } }
  window.AndroidBridge = {
    shareText: function(title, text){ callNative('shareText', {title: title || '', text: text || ''}); },
    saveTextFile: function(name, content){ callNative('saveTextFile', {name: name || 'export.txt', content: content || ''}); },
    printDoc: function(){ callNative('printDoc', {}); }
  };
})();
"""#

    override public func load() {
        if let webView = bridge?.webView {
            webView.configuration.userContentController.addUserScript(
                WKUserScript(source: ShiftPayBridgePlugin.shimJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
    }

    private func presentShare(items: [Any], _ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let vc = self?.bridge?.viewController else { call.resolve(); return }
            let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let pop = activity.popoverPresentationController {
                pop.sourceView = vc.view
                pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
            }
            vc.present(activity, animated: true, completion: nil)
            call.resolve()
        }
    }

    @objc func shareText(_ call: CAPPluginCall) {
        let text = call.getString("text") ?? ""
        presentShare(items: [text], call)
    }

    @objc func saveTextFile(_ call: CAPPluginCall) {
        let name = call.getString("name") ?? "export.txt"
        let content = call.getString("content") ?? ""
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            presentShare(items: [url], call)
        } catch {
            presentShare(items: [content], call)
        }
    }

    @objc func printDoc(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let webView = self?.bridge?.webView else { call.resolve(); return }
            let controller = UIPrintInteractionController.shared
            controller.printFormatter = webView.viewPrintFormatter()
            controller.present(animated: true, completionHandler: nil)
            call.resolve()
        }
    }
}
