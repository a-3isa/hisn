// lib/widgets/loading_indicator.dart
// Reusable loading indicator widgets

import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../utils/constants.dart';

/// LoadingIndicator displays a circular progress indicator with optional message.
// class LoadingIndicator extends StatelessWidget {
//   final String? message;
//   final bool fullScreen;
//   final double size;

//   const LoadingIndicator({
//     super.key,
//     this.message,
//     this.fullScreen = false,
//     this.size = 40,
//   });

//   @override
//   Widget build(BuildContext context) {
//     final widget = Column(
//       mainAxisAlignment: MainAxisAlignment.center,
//       mainAxisSize: MainAxisSize.min,
//       children: [
//         SizedBox(
//           width: size,
//           height: size,
//           child: CircularProgressIndicator(
//             strokeWidth: 3,
//             valueColor: const AlwaysStoppedAnimation<Color>(
//               AppConstants.primaryGreen,
//             ),
//           ),
//         ),
//         if (message != null) ...[
//           const SizedBox(height: 16),
//           Text(
//             message!,
//             style: const TextStyle(
//               fontFamily: 'Inter',
//               fontSize: 14,
//               color: AppConstants.textSecondary,
//             ),
//             textAlign: TextAlign.center,
//           ),
//         ],
//       ],
//     );

//     if (fullScreen) {
//       return Scaffold(
//         backgroundColor: AppConstants.backgroundDark,
//         body: Center(child: widget),
//       );
//     }

//     return Center(child: widget);
//   }
// }

/// ShimmerLoading provides a shimmer effect for loading placeholders.
class ShimmerLoading extends StatelessWidget {
  final Widget child;
  final bool enabled;

  const ShimmerLoading({super.key, required this.child, this.enabled = true});

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;

    return Shimmer.fromColors(
      baseColor: AppConstants.backgroundMid.withValues(alpha: 0.3),
      highlightColor: AppConstants.backgroundMid.withValues(alpha: 0.5),
      child: child,
    );
  }
}

/// LoadingPlaceholder creates placeholder shapes for shimmer loading.
class LoadingPlaceholder extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;

  const LoadingPlaceholder({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppConstants.overlayLight,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}
