import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/nova_options.dart';
import 'nova_style.dart';

/// Frames Nova in whatever space is left, keeping her face in view.
///
/// Only a transform changes when the space does, because resizing the Rive view
/// itself on every frame of the keyboard sliding in would be slow.
class NovaStage extends StatelessWidget {
  const NovaStage({
    super.key,
    required this.camera,
    required this.fullHeight,
    required this.child,
  });

  final NovaCamera camera;

  /// The height this has while nothing covers the page.
  final double fullHeight;
  final Widget child;

  static const _aspectRatio = 1058 / 1500;

  /// Where her chin and neck end in the portrait view, as a share of the
  /// artboard's height.
  static const _portraitNeck = 0.86;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        // At least as wide as the screen: her shoulders are cut off at the
        // artboard's sides, so those must not show.
        final width = (fullHeight * _aspectRatio).clamp(
          constraints.maxWidth,
          constraints.maxWidth * 1.1,
        );
        final artHeight = width / _aspectRatio;

        var scale = 1.0;
        double top;
        if (camera == NovaCamera.full) {
          // Her whole body, unless that would make her tiny.
          scale = (height / artHeight).clamp(0.7, 1.0);
          top = math.max(0, height - artHeight * scale);
        } else if (height >= artHeight) {
          top = height - artHeight;
        } else if (camera == NovaCamera.waist) {
          top = 0;
        } else {
          final bottom = (height / artHeight + 0.2).clamp(_portraitNeck, 1.0);
          top = height - artHeight * bottom;
        }
        final cutOff =
            camera != NovaCamera.full || artHeight * scale > height + 1;

        return ClipRect(
          child: Stack(
            children: [
              Positioned(
                left: (constraints.maxWidth - width) / 2,
                top: 0,
                width: width,
                height: artHeight,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  transformAlignment: Alignment.topCenter,
                  transform: Matrix4.translationValues(0, top, 0)
                    ..scaleByDouble(scale, scale, 1, 1),
                  child: child,
                ),
              ),
              // Fade out the hard edges where the artwork is cut off.
              _Fade(visible: top < 0, height: 24, edge: Alignment.topCenter),
              _Fade(
                visible: cutOff,
                height: math.min(96, height * 0.25),
                edge: Alignment.bottomCenter,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Fade extends StatelessWidget {
  const _Fade({
    required this.visible,
    required this.height,
    required this.edge,
  });

  final bool visible;
  final double height;

  /// The side that is fully faded.
  final Alignment edge;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: edge,
      child: IgnorePointer(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: visible ? 1 : 0,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: edge,
                end: -edge,
                colors: [
                  NovaColors.background,
                  NovaColors.background.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
