/// The choices Nova's Rive file understands.
///
/// `riveValue` must match the enum values in the file exactly (case-sensitive).
/// `label` is what people see and what VoiceOver reads.
library;

enum NovaExpression {
  idle('idle', 'Idle'),
  listening('listening', 'Listening'),
  speaking('speaking', 'Speaking'),
  delighted('delighted', 'Delighted'),
  thinking('thinking', 'Thinking'),
  curious('curious', 'Curious'),
  surprised('surprised', 'Surprised'),
  concerned('concerned', 'Concerned'),
  skeptical('skeptical', 'Skeptical'),
  determined('determined', 'Determined');

  const NovaExpression(this.riveValue, this.label);
  final String riveValue;
  final String label;
}

enum NovaFidget {
  none('none', 'None'),
  headset('headset', 'Adjust Headset'),
  strand('strand', 'Blow Hair Strand'),
  stretch('stretch', 'Stretch');

  const NovaFidget(this.riveValue, this.label);
  final String riveValue;
  final String label;

  /// The fidgets a person can trigger: everything except [none].
  static List<NovaFidget> get playable =>
      values.where((fidget) => fidget != none).toList(growable: false);
}

enum NovaCamera {
  portrait('portrait', 'Portrait'),
  waist('waist', 'Waist'),
  full('full', 'Full Body');

  const NovaCamera(this.riveValue, this.label);
  final String riveValue;
  final String label;
}

/// Mouth shapes for speech.
enum NovaMouth {
  rest('rest', 'Rest'),
  mbp('mbp', 'M B P'),
  ah('ah', 'Ah'),
  ee('ee', 'Ee'),
  oh('oh', 'Oh'),
  oo('oo', 'Oo'),
  fv('fv', 'F V'),
  l('l', 'L');

  const NovaMouth(this.riveValue, this.label);
  final String riveValue;
  final String label;
}
