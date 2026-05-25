# Android Release Integrity

Crash reports that say `Could not find 'libflutter.so'` are release-integrity
failures unless the affected device is running a tampered install. Some reports
also show `Xp0sedBridge`, which is a strong signal that APK inspection may be
modified by rooted/Xposed tooling.

Before publishing an APK or AAB, build release artifacts and run:

```powershell
.\tool\verify_android_artifact.cmd
```

The script fails if any inspected artifact is missing:

- `lib/<abi>/libflutter.so` or `base/lib/<abi>/libflutter.so`
- `lib/<abi>/libapp.so` or `base/lib/<abi>/libapp.so`
- `assets/flutter_assets/assets/content/quran_content_index.json`

If verified release artifacts contain those files, treat remaining
`libflutter.so` reports with `Xp0sedBridge` or similar hooks as likely
device/install tampering unless another app-code stack appears.
