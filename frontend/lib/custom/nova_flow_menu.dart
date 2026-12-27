import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// One button and the menu it opens.
class NovaMenuCategory {
  const NovaMenuCategory({
    required this.title,
    required this.icon,
    required this.items,
  });
  final String title;
  final IconData icon;
  final List<NovaMenuItem> items;
}

class NovaMenuItem {
  const NovaMenuItem({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;

  /// Highlighted as the current choice.
  final bool active;
  final VoidCallback onTap;
}

/// A switch shown under the buttons.
class NovaMenuToggle {
  const NovaMenuToggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
}

/// A row of round buttons, one per category, with toggles underneath. Each opens a scrollable menu that
/// rises from the buttons and closes as soon as something is chosen.
///
/// Fills its parent. While closed, only the buttons and toggles take
/// touches.
class NovaFlowMenu extends StatefulWidget {
  const NovaFlowMenu({
    super.key,
    required this.categories,
    this.toggles = const [],
  });

  final List<NovaMenuCategory> categories;
  final List<NovaMenuToggle> toggles;

  @override
  State<NovaFlowMenu> createState() => _NovaFlowMenuState();
}

class _NovaFlowMenuState extends State<NovaFlowMenu>
    with SingleTickerProviderStateMixin {
  // Flow cannot size itself from its children, so row heights are fixed.
  static const _rowHeight = 52.0;
  static const _headerHeight = 36.0;
  static const _maxWidth = 280.0;
  static const _maxScreenFraction = 0.4;
  static const _buttonSize = 60.0;
  static const _buttonSpacing = 20.0;
  static const _gap = 8.0;

  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 300),
  );
  final _scroll = ScrollController();
  bool _open = false;

  /// The category on show. Kept while closing so its rows can animate out.
  int _category = 0;

  bool _isOpen(int category) => _open && _category == category;

  void _toggle(int category) {
    if (_isOpen(category)) {
      _close();
      return;
    }
    setState(() {
      _open = true;
      _category = category;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _animation.forward(from: 0);
  }

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    _animation.reverse();
  }

  void _choose(NovaMenuItem item) {
    item.onTap();
    _close();
  }

  @override
  void dispose() {
    _animation.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.categories[_category];
    final heights = [_headerHeight, for (final _ in category.items) _rowHeight];
    final rows = [
      _Header(category.title),
      for (final item in category.items)
        _Row(item: item, onTap: () => _choose(item)),
    ];

    return Stack(
      children: [
        // Tapping outside closes the menu without also reaching Nova.
        if (_open)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _close,
            ),
          ),
        SafeArea(
          minimum: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: _maxWidth,
                      maxHeight:
                          MediaQuery.sizeOf(context).height *
                          _maxScreenFraction,
                    ),
                    child: _buildMenu(heights, rows),
                  ),
                ),
                const SizedBox(height: _gap),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: _buttonSpacing,
                  children: [
                    for (var i = 0; i < widget.categories.length; i++)
                      _buildButton(i),
                  ],
                ),
                const SizedBox(height: _gap),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: _gap,
                  children: [
                    for (final toggle in widget.toggles)
                      Flexible(child: _Toggle(toggle)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMenu(List<double> heights, List<Widget> rows) {
    return ExcludeSemantics(
      excluding: !_open,
      child: ExcludeFocus(
        excluding: !_open,
        child: IgnorePointer(
          ignoring: !_open,
          // Rows have a fixed height, so keep very large text inside them.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: SingleChildScrollView(
              controller: _scroll,
              child: Flow(
                delegate: _RisingMenuDelegate(
                  animation: _animation,
                  scroll: _scroll,
                  heights: heights,
                ),
                children: rows,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildButton(int index) {
    final category = widget.categories[index];
    final open = _isOpen(index);
    return Semantics(
      container: true,
      button: true,
      expanded: open,
      label: open ? 'Close ${category.title}' : category.title,
      onTap: () => _toggle(index),
      excludeSemantics: true,
      child: Material(
        color: open ? Colors.white : _accent,
        shape: const CircleBorder(),
        elevation: 6,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _toggle(index),
          child: SizedBox.square(
            dimension: _buttonSize,
            child: Icon(
              open ? Icons.close_rounded : category.icon,
              color: _ink,
              size: 28,
            ),
          ),
        ),
      ),
    );
  }
}

/// Lays rows out top to bottom and slides them up from the buttons.
///
/// Everything happens at paint time, driven by [animation], so opening the menu
/// rebuilds and lays out nothing.
class _RisingMenuDelegate extends FlowDelegate {
  _RisingMenuDelegate({
    required this.animation,
    required this.scroll,
    required this.heights,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final ScrollController scroll;
  final List<double> heights;

  /// Share of the animation spent waiting for the last row to start.
  static const _stagger = 0.4;

  @override
  Size getSize(BoxConstraints constraints) => constraints.constrain(
    Size(constraints.maxWidth, heights.fold(0, (sum, height) => sum + height)),
  );

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: constraints.maxWidth, height: heights[i]);

  @override
  void paintChildren(FlowPaintingContext context) {
    // Unpainted rows cannot be hit either.
    if (animation.isDismissed) return;

    // Rows start at the bottom edge of what is currently scrolled into view.
    final position = scroll.position;
    final viewport = position.viewportDimension;
    final start = position.pixels + viewport;

    var top = 0.0;
    for (var i = 0; i < context.childCount; i++) {
      // Rows nearest the buttons leave first.
      final distance = viewport == 0
          ? 0.0
          : ((start - top - heights[i]) / viewport).clamp(0.0, 1.0);
      final delay = distance * _stagger;
      final t = ((animation.value - delay) / (1 - _stagger)).clamp(0.0, 1.0);
      final eased = Curves.easeOutCubic.transform(t);
      // Rows below the visible area are already past the buttons.
      final y = lerpDouble(math.max(start, top), top, eased)!;
      context.paintChild(
        i,
        transform: Matrix4.translationValues(0, y, 0),
        opacity: eased,
      );
      top += heights[i];
    }
  }

  @override
  bool shouldRelayout(_RisingMenuDelegate old) {
    if (heights.length != old.heights.length) return true;
    for (var i = 0; i < heights.length; i++) {
      if (heights[i] != old.heights[i]) return true;
    }
    return false;
  }

  @override
  bool shouldRepaint(_RisingMenuDelegate old) =>
      animation != old.animation || scroll != old.scroll;
}

// Taken from Nova's jacket and hair.
const _accent = Color(0xFFFF8A24);
const _ink = Color(0xFF1B1930);

class _Header extends StatelessWidget {
  const _Header(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      header: true,
      child: Align(
        alignment: Alignment.centerLeft,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _ink.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Text(
              title,
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.item, required this.onTap});
  final NovaMenuItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = item.active ? _ink : Colors.white;
    return Semantics(
      container: true,
      button: true,
      label: item.label,
      selected: item.active,
      onTap: onTap,
      excludeSemantics: true,
      // The whole 52 px row is tappable; the pill is drawn slightly smaller.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: item.active ? _accent : _ink.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (item.active)
                    Icon(Icons.check_rounded, color: foreground, size: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.toggle);
  final NovaMenuToggle toggle;

  @override
  Widget build(BuildContext context) {
    void flip() => toggle.onChanged(!toggle.value);
    return Semantics(
      container: true,
      label: toggle.label,
      toggled: toggle.value,
      onTap: flip,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: flip,
        child: SizedBox(
          height: 48,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  toggle.value
                      ? Icons.toggle_on_rounded
                      : Icons.toggle_off_outlined,
                  color: toggle.value ? _accent : Colors.white70,
                  size: 36,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    toggle.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
