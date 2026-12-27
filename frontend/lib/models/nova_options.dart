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
