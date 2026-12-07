import Foundation
import UIKit
import WebKit
import Capacitor

/// ShiftPayBridgePlugin — iOS counterpart of the Android shell's native surface for
/// ShiftPay Check: `BillingBridge` (Play Billing) + `AndroidBridge` export/print
/// calls. A document-start user script defines both objects with the exact
/// JS-facing names/signatures the shipped web core already calls; StoreKit 2
/// (product pro_unlock, $0.99 non-consumable) backs billing, and state is
/// pushed through `window.__onBilling` as a JSON string in the Android
/// shape: {"owned": <bool>, "status": ..., "price": "...", "debug": "..."}.
/// The core's promo-code entry is cut from the iOS copy (Jim's 2026-12-02
/// ruling: promo-code entry never ships on iOS), so the promo grant path
/// has no writer on this platform. `getFirstInstallTime` returns this
/// install's first-launch time — every iOS install is a fresh install, so
/// the Android paid-era grandfather leg can never trigger here.
@objc(ShiftPayBridgePlugin)
public class ShiftPayBridgePlugin: CAPPlugin, CAPBridgedPlugin {

    public let identifier = "ShiftPayBridgePlugin"
    public let jsName = "ShiftPayBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "billingBuy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRestore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRefresh", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveTextFile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "shareText", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "printDoc", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "printReport", returnType: CAPPluginReturnPromise)
    ]

    private static let shimJS = #"""
(function(){
  if (window.BillingBridge) return;
  function plugin(){ return window.Capacitor && window.Capacitor.Plugins && window.Capacitor.Plugins.ShiftPayBridge; }
  function callNative(name, opts){ var p = plugin(); if (p && p[name]) { try { var r = p[name](opts || {}); if (r && r.catch) r.catch(function(){}); } catch(e){} } }
  window.__prBillingState = '';
  window.BillingBridge = {
    getState: function(){ callNative('billingRefresh', {}); return window.__prBillingState || ''; },
    refresh: function(){ callNative('billingRefresh', {}); },
    buy: function(){ callNative('billingBuy', {}); },
    restore: function(){ callNative('billingRestore', {}); }
  };
  window.AndroidBridge = {
    saveTextFile: function(name, content){ callNative('saveTextFile', {name: name || 'export.txt', content: content || ''}); },
    shareText: function(title, text){ callNative('shareText', {title: title || '', text: text || ''}); },
    printDoc: function(){ callNative('printDoc', {}); },
    printReport: function(html, title){ callNative('printReport', {html: html || '', title: title || ''}); },
    setSubScreen: function(sub){ window.__prSubScreen = sub; },
    getFirstInstallTime: function(){ return window.__fiTime || Date.now(); }
  };
})();
"""#

    private let store = StoreKitManager()

    override public func load() {
        if let webView = bridge?.webView {
            let ucs = webView.configuration.userContentController
            ucs.addUserScript(WKUserScript(source: ShiftPayBridgePlugin.shimJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
            let defaults = UserDefaults.standard
            if defaults.object(forKey: "fiTime") == nil {
                defaults.set(Date().timeIntervalSince1970 * 1000.0, forKey: "fiTime")
            }
            let fi = Int64(defaults.double(forKey: "fiTime"))
            ucs.addUserScript(WKUserScript(source: "window.__fiTime = \(fi);", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        store.onState = { [weak self] json in self?.pushBilling(json) }
        store.onToast = { [weak self] msg in self?.toast(msg) }
        store.refresh()
        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
        for delay in [2.0, 5.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                self.pushBilling(self.store.stateJSON())
            }
        }
    }

    @objc private func appDidBecomeActive() {
        store.refresh()
        eval("window.__onNativeResume&&window.__onNativeResume()")
    }

    private func eval(_ js: String) {
        DispatchQueue.main.async { [weak self] in
            self?.bridge?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func jsStringLiteral(_ s: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [s]),
              let arr = String(data: data, encoding: .utf8),
              arr.count >= 2 else { return "\"\"" }
        return String(arr.dropFirst().dropLast())
    }

    private func pushBilling(_ json: String) {
        eval("window.__prBillingState=\(jsStringLiteral(json));window.__onBilling&&window.__onBilling(\(jsStringLiteral(json)))")
    }

    private func toast(_ msg: String) {
        eval("window.toast&&window.toast(\(jsStringLiteral(msg)))")
    }

    @objc func billingBuy(_ call: CAPPluginCall) { store.buy(); call.resolve() }
    @objc func billingRestore(_ call: CAPPluginCall) { store.restore(); call.resolve() }
    @objc func billingRefresh(_ call: CAPPluginCall) { store.refresh(); call.resolve() }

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
        presentShare(items: [call.getString("text") ?? ""], call)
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

    @objc func printReport(_ call: CAPPluginCall) {
        let html = call.getString("html") ?? ""
        DispatchQueue.main.async {
            let controller = UIPrintInteractionController.shared
            controller.printFormatter = UIMarkupTextPrintFormatter(markupText: html)
            controller.present(animated: true, completionHandler: nil)
            call.resolve()
        }
    }
}
