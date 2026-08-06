// lib/widgets/app_icon.dart
// Lazily loads a single installed app's launcher icon.

import 'dart:typed_data';

import 'package:device_apps/device_apps.dart';
import 'package:flutter/material.dart';

/// Shows one installed app's icon, fetched per package when the row is built.
///
/// Bulk-fetching icons for every installed app pushes the whole set through the
/// platform channel in one message, which is large enough to OOM inside
/// `StandardMessageCodec.writeBytes` on devices with many apps. Loading one icon
/// at a time keeps each payload small, and the results are cached process-wide
/// so scrolling back does not refetch.
class AppIcon extends StatefulWidget {
  const AppIcon({super.key, required this.packageName, this.size = 40});

  final String packageName;
  final double size;

  /// Cached icon bytes per package. A null value marks "looked up, none found"
  /// so a missing icon is not retried on every rebuild.
  static final Map<String, Uint8List?> _cache = {};

  /// Drop cached bitmaps under memory pressure.
  static void clearCache() => _cache.clear();

  @override
  State<AppIcon> createState() => _AppIconState();
}

class _AppIconState extends State<AppIcon> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AppIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.packageName != widget.packageName) {
      _bytes = null;
      _load();
    }
  }

  Future<void> _load() async {
    final packageName = widget.packageName;

    if (AppIcon._cache.containsKey(packageName)) {
      final cached = AppIcon._cache[packageName];
      if (cached != null && mounted) setState(() => _bytes = cached);
      return;
    }

    Uint8List? bytes;
    try {
      final app = await DeviceApps.getApp(packageName, true);
      if (app is ApplicationWithIcon) bytes = app.icon;
    } catch (_) {
      // Uninstalled mid-scroll or icon unavailable — fall through to the
      // placeholder rather than failing the row.
    }

    AppIcon._cache[packageName] = bytes;
    if (!mounted || bytes == null) return;
    // Guard against the row being recycled onto a different package while the
    // lookup was in flight.
    if (widget.packageName != packageName) return;
    setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: Center(
          child: Text('📱', style: TextStyle(fontSize: widget.size * 0.6)),
        ),
      );
    }
    return Image.memory(
      bytes,
      width: widget.size,
      height: widget.size,
      gaplessPlayback: true,
    );
  }
}
