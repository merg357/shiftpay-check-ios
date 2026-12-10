# shiftpay-check-ios — iOS Build Record

Stage: BUILDING (advanced from NOT STARTED on 2026-12-07, ios-port-push-daily).

## 2026-12-07
- Capacitor 7 + SPM project scaffolded — www/ = shipped Android v1.1.0 flip core (app-src-v2; FREE + $0.99 pro_unlock). iOS cuts: promo entry removed (same span cut as Medic), store wording → App Store (incl. the in-app "Price: $0.99 one-time on Google Play" line → App Store). JS syntax-verified.
- Native bridge: ShiftPayBridgePlugin.swift + StoreKitManager.swift — fleet contract as Medic.
- Deployment target iOS 15.0, version 1.1 (2). Real icon + 2 alternates + splash.
- Bundle ID com.mergifystudios.shiftpaycheck (2A225UN3TT). Profile "ShiftPay Check App Store" 3f84b93c-8d4c-48a6-a363-32c4afbeb109 (ACTIVE).
- GitHub repo merg357/shiftpay-check-ios created + pushed; 7 CI secrets set; compile-proof SUCCESS (47834814354, 47835929454).
- Pricing: FREE + $0.99 pro_unlock IAP. Next: ASC app record → IAP product → signed build → TestFlight → listing pack → submit.

- ASC app record CREATED 2026-12-09: **6845265400** (ShiftPay Check, bundle com.mergifystudios.shiftpaycheck) — via scripted ASC web session (tunnel route, asc_create_app_tun2.py); verified by ASC API GET /v1/apps.
