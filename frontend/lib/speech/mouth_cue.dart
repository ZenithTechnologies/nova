import '../models/nova_options.dart';

/// One mouth shape, held for a while.
///
/// This is all [MouthPlayer] needs, so cues can come from typed text today and
/// from text-to-speech timing later.
class MouthCue {
  const MouthCue({
    required this.mouth,
    required this.start,
    required this.duration,
    required this.wordIndex,
  });

  final NovaMouth mouth;

  /// Measured from the start of the speech.
  final Duration start;
  final Duration duration;

  /// Which whitespace-separated word this belongs to. A pause belongs to the
  /// word before it.
  final int wordIndex;

  Duration get end => start + duration;

  @override
  String toString() =>
      '${mouth.name}@${start.inMilliseconds}+${duration.inMilliseconds}'
      '#$wordIndex';
}
