# Smart Student Dialer — Parent app

The Flutter app parents use to answer their child's calls from school, check balances, recharge and manage calling numbers.
It talks to the ipbx-admin-portal backend (`/api/mobile/parent/*`, `/api/mobile/calls/*`).

## Prerequisites

- Flutter 3.50+ (`flutter doctor`).
- Android: Android Studio or command-line tools with an SDK and a device or emulator.
- iOS: Xcode and CocoaPods, plus a paid Apple developer account. VoIP push and CallKit need a real device.
- A Firebase project with two apps registered:
  - Android app id `com.studentdialer.parent`
  - iOS bundle id `com.studentdialer.parent`
- An APNs auth key (`.p8`), uploaded to Firebase (Project settings → Cloud Messaging) and configured on the backend for VoIP pushes. The backend `APNS_BUNDLE_ID` must be `com.studentdialer.parent`.

## Firebase config (never committed)

Both files are gitignored. Put them in place on each build machine:

| File | Where |
|---|---|
| `google-services.json` | `apps/parent/android/app/` |
| `GoogleService-Info.plist` | `apps/parent/ios/Runner/`, then add it to the Runner target in Xcode |

The Android build fails without `google-services.json`. For a compile-only check without the real project, a placeholder with the right `package_name` works. It can't receive pushes.

## Run

```bash
cd apps/parent
flutter run --dart-define=API_BASE_URL=https://portal.example.com
```

`API_BASE_URL` is required, and the app refuses to start without it.

## Checks

From `mobile/`:

```bash
tool/check.sh   # analyze + tests for sd_core and the parent app
```

## How calls arrive

| Event | Android | iOS |
|---|---|---|
| Ring | FCM data-only, high-priority push → `firebaseBackgroundHandler` → full-screen call UI | APNs VoIP push → `AppDelegate.pushRegistry(...didReceiveIncomingPushWith...)` → CallKit |
| Cancel (missed or hung up) | FCM data push | FCM with `content-available`: "Missed call from …" alert only for missed, silent for hung up/failed |

- Accepting calls `POST /api/mobile/calls/{id}/accept` and joins the LiveKit room with the returned token.
- Declining calls `.../decline`. This also works when the app is closed, through the call plugin's background handler.
- After accepting, the backend holds the ring timeout for 20 s so a slow join (for example a cold start) still connects.
- The ring times out after 30 s, the same as the backend.
- iOS starts its Flutter engine and plugins at launch (`AppDelegate.engine`), and `SceneDelegate` shows that engine. A VoIP push that wakes a closed app can then report the call. Don't switch back to the storyboard's implicit engine.
- CallKit ids are `00000000-0000-4000-8000-<call id padded to 12 digits>`. The same mapping is used in Dart (`callkitUuid`) and in `AppDelegate.swift`. Keep them in sync.

## Device checklist

Run this on real phones against a staging backend before every release. It is not automated.

1. **Android, app closed:** swipe the app away. Place a call from the student kiosk. The phone rings full-screen, including on the lock screen.
2. **iPhone, locked:** lock the phone. Place a call. CallKit rings, showing "Aarav Sharma" and "Saraswati Public School · Audio call".
3. **Accept, audio:** both sides hear each other. The in-call timer runs. Mute and speaker work.
4. **Accept, video:** both videos show. Camera off and flip camera work. Hang up ends the call on both sides.
5. **Decline:** the call shows "Declined" in the Calls tab.
6. **No answer for 30 s:** the ringing stops, a missed-call notification appears, and the call shows "Missed" (orange) in the Calls tab.
7. **Student hangs up while ringing:** the ringing stops on the phone.
8. **Accept late:** let the call ring out, then try to accept from a stale notification. The app shows "This call has already ended." and doesn't connect.
9. **Recharge:** use the Cashfree sandbox and pay with a test card. After returning to the app, the sheet shows "₹ … added." and the balance updates. Close the payment page without paying: the sheet says "Payment not confirmed yet…" after about 2 minutes.
10. **Calling numbers:** as a primary contact, add a slot-3 number with the OTP sent to that number. The new number receives the app-link SMS.
11. **Sign-out and expiry:** sign out, then sign in again. Revoke the token on the server: the next action returns to the login screen.
12. **Token refresh:** reinstall the app and sign in. Calls ring on the reinstalled app.
