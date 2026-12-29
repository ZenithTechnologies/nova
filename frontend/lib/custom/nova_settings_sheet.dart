import 'package:flutter/material.dart';

import '../models/nova_options.dart';
import '../services/nova_controller.dart';
import '../speech/mouth_player.dart';
import 'nova_style.dart';

/// Mood, smirk, speed, and a way to try each mouth shape.
class NovaSettingsSheet extends StatelessWidget {
  const NovaSettingsSheet({
    super.key,
    required this.nova,
    required this.player,
    required this.speed,
    required this.onSpeedChanged,
  });

  final NovaController nova;
  final MouthPlayer player;
  final ValueNotifier<double> speed;
  final ValueChanged<double> onSpeedChanged;

  void _reset() {
    nova.setMood(0);
    nova.setSmirk(0);
    onSpeedChanged(1);
    nova.setMouthOpen(0);
    if (!player.isPlaying) nova.setMouth(NovaMouth.rest);
  }

  void _tryShape(NovaMouth mouth) {
    // Otherwise the next cue would replace it at once.
    player.stop();
    nova.setMouth(mouth);
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: SliderTheme(
        data: const SliderThemeData(
          activeTrackColor: NovaColors.orange,
          inactiveTrackColor: Color(0xFF4A4370),
          disabledActiveTrackColor: Color(0xFF4A4370),
          disabledInactiveTrackColor: Color(0xFF4A4370),
          thumbColor: NovaColors.text,
          disabledThumbColor: NovaColors.dimText,
          overlayColor: Color(0x33FF8A12),
          trackHeight: 4,
          tickMarkShape: RoundSliderTickMarkShape(tickMarkRadius: 0),
        ),
        child: ListenableBuilder(
          listenable: Listenable.merge([nova, player, speed]),
          builder: (context, _) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(child: _heading('Settings', 18)),
                    TextButton(
                      onPressed: _reset,
                      style: TextButton.styleFrom(
                        foregroundColor: NovaColors.blue,
                        minimumSize: const Size(64, 48),
                      ),
                      child: const Text('Reset'),
                    ),
                    NovaIconButton(
                      icon: Icons.close_rounded,
                      label: 'Close settings',
                      color: Colors.transparent,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    12 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SliderRow(
                        label: 'Mood',
                        value: nova.mood,
                        min: -100,
                        max: 100,
                        onChanged: nova.setMood,
                      ),
                      _SliderRow(
                        label: 'Smirk',
                        value: nova.smirk,
                        max: 100,
                        onChanged: nova.setSmirk,
                      ),
                      _SliderRow(
                        label: 'Speed',
                        value: speed.value,
                        min: 0.5,
                        max: 1.5,
                        divisions: 20,
                        format: (value) => '${value.toStringAsFixed(2)}x',
                        onChanged: onSpeedChanged,
                      ),
                      const SizedBox(height: 8),
                      _heading('Test shapes', 15),
                      const SizedBox(height: 8),
                      for (final row in [
                        NovaMouth.values.take(4),
                        NovaMouth.values.skip(4),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            spacing: 8,
                            children: [
                              for (final mouth in row)
                                Expanded(
                                  child: NovaPill(
                                    label: mouth.label,
                                    selected: nova.mouth == mouth,
                                    onTap: () => _tryShape(mouth),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      // Stays at 0 while she talks, until there is a voice.
                      _SliderRow(
                        label: 'Open',
                        semanticLabel: 'Mouth open',
                        value: nova.mouthOpen,
                        max: 100,
                        onChanged: player.isPlaying ? null : nova.setMouthOpen,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String text, double size) => Semantics(
    header: true,
    child: Text(
      text,
      style: TextStyle(
        color: NovaColors.text,
        fontSize: size,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// A rounded choice, 44 px high.
class NovaPill extends StatelessWidget {
  const NovaPill({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.color = NovaColors.purple,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 44,
        decoration: BoxDecoration(
          color: selected ? NovaColors.orange : color,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                widthFactor: 1,
                // Large text shrinks to fit instead of being cut off.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: selected ? NovaColors.ink : NovaColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
    this.min = 0,
    this.divisions,
    this.format,
    this.semanticLabel,
  });

  final String label;
  final String? semanticLabel;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String Function(double value)? format;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    String show(double value) => format?.call(value) ?? '${value.round()}';
    const style = TextStyle(color: NovaColors.dimText, fontSize: 14);
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          ExcludeSemantics(
            child: SizedBox(width: 56, child: Text(label, style: style)),
          ),
          Expanded(
            child: Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              semanticFormatterCallback: (value) =>
                  '${semanticLabel ?? label} ${show(value)}',
              onChanged: onChanged,
            ),
          ),
          ExcludeSemantics(
            child: SizedBox(
              width: 48,
              child: Text(show(value), textAlign: TextAlign.end, style: style),
            ),
          ),
        ],
      ),
    );
  }
}
