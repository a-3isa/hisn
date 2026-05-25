# TestFlight: Beta App Description Required

If Codemagic fails with:

```text
Beta App Description is missing. Beta App Description is required to submit a build for external testing.
```

then the app has not had its **Beta App Description** set in App Store Connect. This is required for **external** TestFlight testing.

## Fix (recommended): Add Beta App Description in App Store Connect

Do this once (per app). After that, automated TestFlight submissions will succeed.

1. Go to [App Store Connect](https://appstoreconnect.apple.com/) → **My Apps** → select **Hisn**.
2. Open the **TestFlight** tab.
3. In the left sidebar, under **iOS**, select **Test Information** (or the app version → Test Information).
4. Fill in **Beta App Description** (often labeled **What to Test**):
   - Describe what testers should focus on (e.g. “This build includes … Please test …”).
   - Apple requires this for builds that are submitted for **external** testing.
5. Save.

Then re-run your Codemagic workflow; the same build can be re-uploaded, or trigger a new build.

## Alternative: Internal testing only (no description required)

If you only need **internal** testers (up to 100 team members), you can avoid Beta App Review and the Beta App Description:

- Use **internal testing** in TestFlight (add internal testers; do not submit for “external testing”).
- For the **build** to be internal-only, use internal-only export options during code signing (see Codemagic docs: “TestFlight Internal Testing Only”).
- If you turn off automatic submission to TestFlight in Codemagic (`submit_to_testflight: false`), the IPA is only uploaded; you can then in App Store Connect submit for internal testing only and add the description later if you enable external testing.

## Summary

| Goal                         | Action                                                |
|-----------------------------|--------------------------------------------------------|
| External TestFlight testing | Add **Beta App Description** in App Store Connect     |
| Internal testing only       | Use internal testers; Beta App Description not required |
