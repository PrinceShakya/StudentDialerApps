# Smart Student Dialer kiosk (school tablet)

Android-only Flutter app for the shared school tablet. Students log in with Student ID + PIN
(or their face) and call the contacts on their list. Plan:
`docs/superpowers/plans/2026-12-19-student-kiosk-app.md`.

## Build

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://<portal-host>
```

**Sign with the fleet key before provisioning any tablet.** A Device Owner app can only be
updated by an APK signed with the same key and can't be uninstalled, so a lost or wrong key
means factory-resetting every tablet. Create the key once, keep it (and its passwords) backed up
off this machine, and point `android/key.properties` (git-ignored) at it:

```properties
storeFile=/secure/path/student-dialer-fleet.jks
storePassword=…
keyAlias=fleet
keyPassword=…
```

Without `key.properties` the release build is debug-signed — only for trying it out.

Without `API_BASE_URL` the app shows only a "Build with --dart-define=…" message.

## Face model

Face login uses a face-embedding TensorFlow Lite model at `assets/models/face_embedding.tflite`.
The current one is **AuraFace-v1** by fal (Apache-2.0, trained on commercially usable data:
https://huggingface.co/fal/AuraFace-v1), int8 TFLite build `auraface.tflite` from
https://huggingface.co/Kinglord1090/auraface-v1-tflite
(SHA-256 `b625fdba62049c8d45efdda8c9e81363142e030d9e637c858046c32483da0e45`, 66 MB).
Contract in `lib/face/face_types.dart` (`FaceModelSpec`): 112×112 RGB NHWC float input
normalized as `(v − 127.5) / 127.5`, 512-float output, model version `auraface-v1-512`.

- Using a different model: change `FaceModelSpec` (input size, dims, mean/std, **version**).
  A new version makes the tablet ignore faces enrolled with the old model, so students
  re-enrol from their home screen.
- Without the file the app still works: "Log in with face" and the face card are hidden.
- Threshold: super admin → school → **Face match threshold** (blank = 0.80; higher is
  stricter). Two students whose scores are within 0.05 of each other always fall back to PIN.

Only embeddings leave the tablet; camera frames are never saved.

## Provisioning a tablet

1. Factory-reset the tablet and skip adding a Google account (Device Owner needs no accounts).
2. Enable USB debugging, install the APK: `adb install app-release.apk`.
3. Make the app Device Owner:
   `adb shell dpm set-device-owner com.studentdialer.kiosk/.KioskAdminReceiver`
4. Open the app. A school admin signs in once on **Set up this tablet** (super admins also
   enter the school ID). The tablet is now linked; the app pins itself (lock task) and is the
   home screen.

If the Set-up screen says "Kiosk lock is off on this tablet.", step 3 didn't take.
As Device Owner the app also becomes the permanent home screen and is granted the microphone
and camera itself, so students never see a permission prompt.

To unprovision: factory reset (a Device Owner can't be removed with adb). Revoking the tablet in
the admin portal only sends it back to Set up.

## Device checklist

- [ ] Provision as above with the fleet-signed APK; Home/Recents can't leave the app; it restarts into itself after reboot.
- [ ] No mic/camera permission prompt appears on the first call or face login.
- [ ] Link the tablet; the school name shows on Student login.
- [ ] PIN login; wrong PIN shows "Student ID or PIN is wrong."
- [ ] Dashboard: talk time, ₹ balance, calling hours, contacts; "Not on the app yet" greyed.
- [ ] Idle 30 s on the dashboard → logged out; touching resets the countdown.
- [ ] Turn on face login (5 pictures), log out, log in with face — in normal and dim light.
- [ ] A printed photo or a phone showing a photo must not pass the blink step.
- [ ] A sibling's face must not log in as the other sibling (falls back to PIN).
- [ ] Turn face login off; after the next sync the face no longer logs in.
- [ ] Audio call to a parent phone: ringing, connected timer, mute, hang up, outcome, logout.
- [ ] Video call: both videos, switch camera, "1 minute left" near the end of balance.
- [ ] Call outside calling hours → "You can call only during calling hours."
- [ ] Balance runs out mid-call → "Talk time finished." and logout.
- [ ] Parent declines / doesn't answer → matching outcome copy, then logout.
- [ ] Revoke the tablet in the portal → it returns to Set up this tablet.
