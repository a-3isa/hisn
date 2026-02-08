# Building for App Store Without Family Controls

If you cannot receive the **Family Controls** capability from Apple, you can upload Hesn with the **notification content feature only** (verse/dhikr in notifications). App selection and Screen Time shields will be disabled in that build.

## 1. Build with the flag

```bash
flutter build ios --dart-define=HESN_USE_FAMILY_CONTROLS=false
```

This makes the app:
- Skip the app selection screen after onboarding (go straight to home).
- Hide the "Reminder Apps" / protected apps section on the home screen.
- Not call iOS Screen Time / Family Controls APIs (Dart side).

You must **also** build the iOS app with the **ReleaseNoFC** configuration (step 2) so the Swift code compiles without Family Controls and uses the no-FC entitlements.

## 2. Use the ReleaseNoFC configuration (Swift + entitlements)

The project includes a **ReleaseNoFC** build configuration that:

- Sets the Swift flag **HESN_NO_FAMILY_CONTROLS** so all Family Controls code (ScreenTimeManager, ScreenTimeService, UnlockCoordinator, and related code in AppDelegate) is compiled out.
- Uses **Runner/RunnerNoFamilyControls.entitlements** (App Groups only; no Family Controls capability).

**In Xcode:**

1. Open `ios/Runner.xcworkspace`.
2. Create or edit a scheme: **Product → Scheme → Edit Scheme** (or Manage Schemes). Duplicate the **Runner** scheme and name it e.g. **Runner (No Family Controls)**.
3. In the duplicated scheme, set **Run** and **Archive** to use the **ReleaseNoFC** configuration (instead of Release).
4. When building the no-FC app, select this scheme and build/archive.

The file `RunnerNoFamilyControls.entitlements` is in the repo; it has App Groups only (no `com.apple.developer.family-controls`). The ReleaseNoFC configuration already points the Runner target at this file.

## 3. Remove Shield extensions from the build

So the app doesn’t request Family Controls at all:

1. In Xcode, select the **Runner** project in the navigator.
2. Select the **Runner** target.
3. Open **Build Phases** → **Embed App Extensions**.
4. Remove **ShieldAction** and **ShieldConfiguration** (or leave them in the project but remove them from "Embed App Extensions" so they aren’t included in the IPA).

Alternatively, create a second target (e.g. "RunnerNotificationOnly") that has no extensions and uses `RunnerNoFamilyControls.entitlements`, and archive that target.

## 4. Building with Codemagic (GUI)

### Passing the dart-define

1. In **Codemagic** → your app → **Workflows** → open the **iOS** workflow.
2. In the **Build** section, find the step that runs the Flutter iOS build (e.g. "Build iOS" or "Flutter build").
3. In **Build arguments** / **Additional build arguments** (or "Flutter build arguments"), add:
   ```
   --dart-define=HESN_USE_FAMILY_CONTROLS=false
   ```
   Use this only for the **notification-only** (no Family Controls) build. For the full app, leave this empty or use `true`.

### Two workflows

- **Full app (with Family Controls):** Do not set the dart-define (or set `HESN_USE_FAMILY_CONTROLS=true`). Use the default **Release** configuration and include Shield extensions.
- **Notification only (no Family Controls):** Set `--dart-define=HESN_USE_FAMILY_CONTROLS=false` and build/archive with the **ReleaseNoFC** configuration (see section 2). Remove Shield extensions from the Runner target (section 3) so they are not embedded. Easiest: use a scheme that uses ReleaseNoFC and a branch where "Embed App Extensions" has Shield extensions removed, and point the Codemagic workflow to that branch.

### Where in Codemagic GUI

Under **Build** → **Build for platform** → **iOS**, expand the Flutter build step and look for **Build arguments** or **Additional arguments**. Enter: `--dart-define=HESN_USE_FAMILY_CONTROLS=false` for the notification-only build.

## 5. Archive and upload

1. In Xcode, choose **Product → Archive**.
2. Distribute the archive to App Store Connect.

The uploaded app will only use the **content notification** feature (verse/dhikr notifications on an interval). Users will not see app selection or Screen Time–based blocking.

## Re-enabling Family Controls later

To ship a build with Family Controls again:

1. Build **without** the flag:  
   `flutter build ios`  
   (or with `--dart-define=HESN_USE_FAMILY_CONTROLS=true`).
2. In Xcode, switch Runner’s entitlements back to `Runner.entitlements` and re-add the Family Controls capability and the Shield extensions to the target.
