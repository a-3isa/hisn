# Known Android log messages (not app bugs)

These messages can appear in logcat on some devices. They come from the system or GPU driver, not from app logic.

## SELinux / vendor properties

- `avc: denied { read } ... vendor_display_prop`
- `Access denied finding property "vendor.display.enable_optimal_refresh_rate"`
- `Access denied finding property "vendor.gpp.create_frc_extension"`

**Cause:** SELinux or vendor policy blocks reading certain display properties.  
**Action:** None. Safe to ignore. Does not affect app behavior.

## GraphicBuffer / GPU format

- `GetGpuPixelFormat: No map for format: 0x38` / `0x3b`
- `Unknown Format 0` (AdrenoUtils)
- `GraphicBuffer(...) failed (Unknown error -7)`

**Cause:** GPU driver (e.g. Adreno) does not support some pixel formats used by the graphics stack (Flutter/Skia).  
**Action:** None in app code. If you see visible glitches, try another device or OS update. Updating Flutter may help in future.

## Choreographer “Skipped N frames”

- `Skipped 114 frames! The application may be doing too much work on its main thread.`

**Cause:** Heavy work (e.g. DB queries like `getChunk`) on the main isolate during navigation.  
**Action:** The app yields before overlay→Quran DB work to allow the first frame to draw. Further improvement would require moving DB work to an isolate.
