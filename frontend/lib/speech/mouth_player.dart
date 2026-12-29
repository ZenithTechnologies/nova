import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../models/nova_options.dart';
import 'mouth_cue.dart';

/// Plays mouth cues from any source.
///
/// Every frame it looks up the cue for the time elapsed on a single [Ticker],
/// so a slow frame can never make later cues late. Notifies when it starts,
/// stops, or reaches another word.
class MouthPlayer extends ChangeNotifier {
  MouthPlayer({required TickerProvider vsync, required this.onMouth}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Called with each new shape. The last one is always [NovaMouth.rest].
  final ValueChanged<NovaMouth> onMouth;

  late final Ticker _ticker;
  List<MouthCue> _cues = const [];
  int _index = 0;
  NovaMouth? _mouth;

  /// Where in the speech the ticker was started.
  Duration _startedAt = Duration.zero;
  Duration _position = Duration.zero;

  bool get isPlaying => _ticker.isActive;

  /// The word being mouthed, or null when not playing.
  int? get wordIndex => isPlaying ? _cues[_index].wordIndex : null;

  bool get canReplay => _cues.isNotEmpty;

  /// Plays [cues], which must be in time order, instead of anything playing.
  void play(List<MouthCue> cues) {
    _ticker.stop();
    _cues = List.unmodifiable(cues);
    _index = 0;
    _mouth = null;
    if (_cues.isEmpty) {
      _setMouth(NovaMouth.rest);
    } else {
      _startAt(Duration.zero);
      _setMouth(_cues.first.mouth);
    }
    notifyListeners();
  }

  void replay() {
    if (canReplay) play(_cues);
  }

  /// Swaps in the same speech at another speed, without losing the place.
  /// [cues] must have the same shapes in the same order.
  void retime(List<MouthCue> cues) {
    assert(cues.length == _cues.length);
    final old = isPlaying ? _cues[_index] : null;
    _cues = List.unmodifiable(cues);
    if (old == null) return;
    final done =
        (_position - old.start).inMicroseconds / old.duration.inMicroseconds;
    final cue = _cues[_index];
    _ticker.stop();
    _startAt(cue.start + cue.duration * done.clamp(0.0, 1.0));
  }

  void stop() {
    if (!isPlaying) return;
    _finish();
    notifyListeners();
  }

  void _startAt(Duration position) {
    _startedAt = position;
    _position = position;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    _position = _startedAt + elapsed;
    if (_position >= _cues.last.end) {
      stop();
      return;
    }
    final word = wordIndex;
    while (_index + 1 < _cues.length && _cues[_index + 1].start <= _position) {
      _index++;
    }
    _setMouth(_cues[_index].mouth);
    if (wordIndex != word) notifyListeners();
  }

  void _setMouth(NovaMouth mouth) {
    if (mouth == _mouth) return;
    _mouth = mouth;
    onMouth(mouth);
  }

  void _finish() {
    _ticker.stop();
    _setMouth(NovaMouth.rest);
  }

  /// Leaves the mouth at rest.
  @override
  void dispose() {
    if (isPlaying) _finish();
    _ticker.dispose();
    super.dispose();
  }
}
