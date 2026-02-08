# Building for App Store Without Family Controls

If you cannot receive the **Family Controls** capability from Apple, you can upload Hesn with the **notification content feature only** (verse/dhikr in notifications). App selection and Screen Time shields will be disabled in that build.

---

## Step-by-step: Notification-only build

Follow these steps in order.

### On your machine (local archive)

| Step | What to do |
|------|-------------|
| **1** | Remove Shield extensions from the Xcode project so they aren’t built or signed: run from the **project root** (e.g. `d:\hisn` or `~/clone`): `ruby ios/scripts/strip_shield_extensions_for_no_fc.rb` |
| **2** | Build the Flutter app with the no-FC flag: `flutter build ios --dart-define=HESN_USE_FAMILY_CONTROLS=false` |
| **3** | Open `ios/Runner.xcworkspace` in Xcode. |
| **4** | Set the scheme to use **ReleaseNoFC**: **Product → Scheme → Edit Scheme** → set **Run** and **Archive** to **ReleaseNoFC** (duplicate Runner scheme first if you want to keep “Release” for the full app). |
| **5** | **Product → Archive**. Sign with your **main app** distribution certificate and provisioning profile (no Family Controls, no extension profiles). |
| **6** | Distribute the archive to App Store Connect. |
| **7** | (Optional) To build the full app again later: `git checkout -- ios/Runner.xcodeproj/project.pbxproj` |

### On Codemagic (CI)

| Step | What to do |
|------|-------------|
| **1** | In the workflow, add a **Script** step that runs **before** the iOS build/archive: `ruby ios/scripts/strip_shield_extensions_for_no_fc.rb` (run from the repo root, e.g. `$CM_BUILD_DIR` or `$CLONE_DIR`). |
| **2** | In the **Flutter build** step, set **Build arguments** to: `--dart-define=HESN_USE_FAMILY_CONTROLS=false` |
| **3** | In the **Xcode build/archive** step, set the scheme to use the **ReleaseNoFC** configuration for **Archive** (e.g. use or create a scheme “Runner (No FC)” with Archive → ReleaseNoFC). |
| **4** | In **Code signing**, add only the **main app** distribution certificate and **main app** provisioning profile. Do **not** add profiles for ShieldAction or ShieldConfiguration. The main app profile must **not** include the Family Controls capability. |
| **5** | Run the workflow; the produced IPA is notification-only. |
| **6** | (Optional) To build the full app in another workflow, do **not** run the strip script and do **not** set the dart-define; use the default Release configuration and all three profiles. |

### Checklist

- [ ] Strip script run (removes Shield extensions from Runner target)
- [ ] Flutter build with `--dart-define=HESN_USE_FAMILY_CONTROLS=false`
- [ ] (Optional) Use scheme "Runner (No FC)" for Archive, or rely on script making Release use no-FC
- [ ] Signing uses only the main app certificate + main app profile (no FC, no extension profiles)

---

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

## 4. Building with Codemagic (or other CI)

### Option A: Notification-only build (no Family Controls) – recommended if you don’t have FC approval

Use this when you see errors like “provisioning profile doesn’t include Family Controls” or “no profiles for com.ahmed.hisn.ShieldAction / ShieldConfiguration”. This build does **not** need Family Controls or extension profiles.

1. **Before the Xcode archive step**, run the script that removes Shield extensions from the Runner target (so they are not built or signed):
   ```bash
   ruby ios/scripts/strip_shield_extensions_for_no_fc.rb
   ```
   (Or in Codemagic: add a **Script** step before “Build iOS” that runs the above. Use the same repo clone so the next step sees the modified project.)

2. **Flutter build arguments:** set  
   `--dart-define=HESN_USE_FAMILY_CONTROLS=false`

3. **Xcode build/archive:** use the **ReleaseNoFC** configuration (and a scheme that uses ReleaseNoFC for Archive). The Runner target will use `RunnerNoFamilyControls.entitlements` and no extensions.

4. **Signing:** use your **existing** distribution certificate and the **main app** provisioning profile only. The profile must **not** include the Family Controls capability (no need for Shield extension profiles).

After the build, restore the project from git if you need to build the full app again:  
`git checkout -- ios/Runner.xcodeproj/project.pbxproj`

### Option B: Full app (with Family Controls)

You need the Family Controls capability and profiles for the app and both extensions:

1. **Apple Developer:**  
   - App ID for the main app (`com.ahmed.hisn`) **with** Family Controls capability.  
   - App IDs for **com.ahmed.hisn.ShieldAction** and **com.ahmed.hisn.ShieldConfiguration** (with Family Controls if required for extensions).  
   - Provisioning profiles for all three (e.g. “iOS App Store” for the app and “iOS App Development” or matching distribution for the two extensions).

2. **Codemagic:** add the distribution certificate and **all three** provisioning profiles in the workflow. Do **not** run the strip script; do **not** set `HESN_USE_FAMILY_CONTROLS=false`. Use the default **Release** configuration.

3. If you still see “provisioning profile doesn’t include Family Controls”, regenerate the main app profile in Apple Developer after enabling Family Controls on the App ID, then re-download and use that profile in Codemagic.

### Passing the dart-define (Codemagic GUI)

1. In **Codemagic** → your app → **Workflows** → open the **iOS** workflow.
2. In the **Build** section, find the step that runs the Flutter iOS build.
3. In **Build arguments** / **Additional build arguments**, add:  
   `--dart-define=HESN_USE_FAMILY_CONTROLS=false`  
   **only** for the notification-only (no-FC) workflow.

### Where in Codemagic GUI

Under **Build** → **Build for platform** → **iOS**, set **Build arguments** to `--dart-define=HESN_USE_FAMILY_CONTROLS=false` for the no-FC build. Ensure the **Xcode scheme** uses the **ReleaseNoFC** configuration for Archive, and that the strip script runs before the archive step.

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
