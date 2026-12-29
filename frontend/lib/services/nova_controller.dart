import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:rive/rive.dart' as rive;

import '../models/nova_options.dart';

// Names inside the Rive file. They are case-sensitive, and this is the only
// file in the app that should know them.
const _asset = 'assets/rive/nova_with_mouth.riv';
const _artboard = 'Nova - Painted';
const _stateMachine = 'State Machine 1';
const _viewModel = 'NovaViewModel';

const _expression = 'expression';
const _fidget = 'fidget';
const _camera = 'camera';
const _autoFidgets = 'autoFidgets';
const _followPointer = 'followPointer';
const _userVisible = 'userVisible';
const _lookX = 'lookX';
const _lookY = 'lookY';
const _turnX = 'turnX';
const _mouth = 'mouth';
const _mood = 'mood';
const _smirk = 'smirk';
const _mouthOpen = 'mouthOpen';

/// A problem with Nova that is worth showing on screen.
class NovaException implements Exception {
  const NovaException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Raw access to a loaded Nova. [NovaController] decides what to write; the rig
/// only reads and writes. Tests replace it with a fake.
abstract interface class NovaRig {
  void setEnum(String property, String value);
  void setBool(String property, bool value);
  void setNumber(String property, double value);

  /// Calls [onChanged] when the file itself, or a setter, changes [property].
  void listenEnum(String property, ValueChanged<String> onChanged);

  /// The widget that draws Nova.
  Widget buildView();

  void dispose();
}

enum NovaStatus { loading, ready, error }

/// Loads Nova and drives her. Everything that controls Nova goes through here.
class NovaController extends ChangeNotifier {
  NovaController({Future<NovaRig> Function()? loadRig})
    : _loadRig = loadRig ?? _RiveNovaRig.load;

  final Future<NovaRig> Function() _loadRig;
  NovaRig? _rig;
  bool _disposed = false;

  NovaStatus get status => _status;
  NovaStatus _status = NovaStatus.loading;

  /// Set when [status] is [NovaStatus.error].
  String? get errorMessage => _errorMessage;
  String? _errorMessage;

  NovaExpression get expression => _currentExpression;
  NovaExpression _currentExpression = NovaExpression.idle;

  /// The fidget playing now, or [NovaFidget.none].
  NovaFidget get fidget => _currentFidget;
  NovaFidget _currentFidget = NovaFidget.none;

  NovaCamera get camera => _currentCamera;
  NovaCamera _currentCamera = NovaCamera.portrait;

  NovaMouth get mouth => _currentMouth;
  NovaMouth _currentMouth = NovaMouth.rest;

  /// -100 is a frown, 0 resting, 40 a closed smile, 65 a toothy smile and 100
  /// a grin.
  double get mood => _currentMood;
  double _currentMood = 0;

  /// From 0 to 100.
  double get smirk => _currentSmirk;
  double _currentSmirk = 0;

  /// How far voice volume opens the mouth, from 0 to 100.
  double get mouthOpen => _currentMouthOpen;
  double _currentMouthOpen = 0;

  bool get followPointer => _followsPointer;
  bool _followsPointer = true;

  /// Whether Nova is following a touch right now.
  bool _followingTouch = false;

  bool get autoFidgets => _playsAutoFidgets;
  bool _playsAutoFidgets = false;

  /// Loads Nova and applies the starting values. Never throws: failures end up
  /// in [status] and [errorMessage].
  Future<void> load() async {
    NovaRig? rig;
    try {
      rig = await _loadRig();
      if (_disposed) {
        rig.dispose();
        return;
      }
      _applyDefaults(rig);
      rig.listenEnum(_expression, _onExpressionChanged);
      rig.listenEnum(_fidget, _onFidgetChanged);
      rig.listenEnum(_camera, _onCameraChanged);
      _rig = rig;
      _status = NovaStatus.ready;
    } catch (error, stackTrace) {
      rig?.dispose();
      if (_disposed) return;
      debugPrint('Nova failed to load: $error\n$stackTrace');
      _errorMessage = '$error';
      _status = NovaStatus.error;
    }
    notifyListeners();
  }

  /// The file is saved with values left over from testing, so set every one.
  void _applyDefaults(NovaRig rig) {
    rig.setEnum(_expression, _currentExpression.riveValue);
    rig.setEnum(_fidget, _currentFidget.riveValue);
    rig.setEnum(_camera, _currentCamera.riveValue);
    rig.setBool(_autoFidgets, _playsAutoFidgets);
    // Only on during a touch. See [followTouch].
    rig.setBool(_followPointer, false);
    // Reserved for face tracking.
    rig.setBool(_userVisible, false);
    rig.setNumber(_lookX, 0);
    rig.setNumber(_lookY, 0);
    rig.setNumber(_turnX, 0);
    rig.setEnum(_mouth, _currentMouth.riveValue);
    rig.setNumber(_mood, _currentMood);
    rig.setNumber(_smirk, _currentSmirk);
    rig.setNumber(_mouthOpen, _currentMouthOpen);
  }

  /// Holds [expression] until another is chosen. Nova's file cancels a
  /// running fidget when this is not idle.
  void setExpression(NovaExpression expression) {
    final rig = _rig;
    if (rig == null) return;
    rig.setEnum(_expression, expression.riveValue);
    _currentExpression = expression;
    notifyListeners();
  }

  /// Plays [fidget] once. Fidgets only play while idle, so this goes to idle
  /// first. Nova's file sets the fidget back to none when it finishes.
  void playFidget(NovaFidget fidget) {
    final rig = _rig;
    if (rig == null) return;
    rig.setEnum(_expression, NovaExpression.idle.riveValue);
    rig.setEnum(_fidget, fidget.riveValue);
    _currentExpression = NovaExpression.idle;
    _currentFidget = fidget;
    notifyListeners();
  }

  void setCamera(NovaCamera camera) {
    final rig = _rig;
    if (rig == null) return;
    rig.setEnum(_camera, camera.riveValue);
    _currentCamera = camera;
    notifyListeners();
  }

  void setMouth(NovaMouth mouth) {
    final rig = _rig;
    if (rig == null) return;
    rig.setEnum(_mouth, mouth.riveValue);
    _currentMouth = mouth;
    notifyListeners();
  }

  /// See [mood] for the range.
  void setMood(double mood) {
    final rig = _rig;
    if (rig == null) return;
    _currentMood = mood.clamp(-100.0, 100.0);
    rig.setNumber(_mood, _currentMood);
    notifyListeners();
  }

  /// See [smirk] for the range.
  void setSmirk(double smirk) {
    final rig = _rig;
    if (rig == null) return;
    _currentSmirk = smirk.clamp(0.0, 100.0);
    rig.setNumber(_smirk, _currentSmirk);
    notifyListeners();
  }

  /// See [mouthOpen] for the range.
  void setMouthOpen(double amount) {
    final rig = _rig;
    if (rig == null) return;
    _currentMouthOpen = amount.clamp(0.0, 100.0);
    rig.setNumber(_mouthOpen, _currentMouthOpen);
    notifyListeners();
  }

  /// Whether Nova looks and turns toward a touch.
  void setFollowPointer(bool enabled) {
    if (_rig == null) return;
    if (!enabled) endTouch();
    _followsPointer = enabled;
    notifyListeners();
  }

  /// Turns Nova toward a touch at [x], from -1 (left edge of the view) to 1
  /// (right edge), until [endTouch]. Does nothing unless [followPointer] is on.
  /// Nova's file finds the touch for her eyes by itself, and smooths the turn.
  void followTouch(double x) {
    final rig = _rig;
    if (rig == null || !_followsPointer) return;
    if (!_followingTouch) {
      _followingTouch = true;
      rig.setBool(_followPointer, true);
    }
    rig.setNumber(_turnX, x.clamp(-1.0, 1.0));
  }

  /// Faces Nova forward again. Left on, the file would keep her eyes on the
  /// last place touched.
  void endTouch() {
    final rig = _rig;
    if (rig == null || !_followingTouch) return;
    _followingTouch = false;
    rig.setBool(_followPointer, false);
    rig.setNumber(_turnX, 0);
  }

  /// Whether Nova plays a random fidget after idling for a while.
  void setAutoFidgets(bool enabled) {
    final rig = _rig;
    if (rig == null) return;
    rig.setBool(_autoFidgets, enabled);
    _playsAutoFidgets = enabled;
    notifyListeners();
  }

  /// Draws Nova. Only valid once [status] is [NovaStatus.ready].
  Widget buildView() => _rig!.buildView();

  void _onExpressionChanged(String value) {
    for (final option in NovaExpression.values) {
      if (option.riveValue == value && option != _currentExpression) {
        _currentExpression = option;
        _notifyFromRive();
      }
    }
  }

  void _onFidgetChanged(String value) {
    for (final option in NovaFidget.values) {
      if (option.riveValue == value && option != _currentFidget) {
        _currentFidget = option;
        _notifyFromRive();
      }
    }
  }

  void _onCameraChanged(String value) {
    for (final option in NovaCamera.values) {
      if (option.riveValue == value && option != _currentCamera) {
        _currentCamera = option;
        _notifyFromRive();
      }
    }
  }

  /// Rive can report changes while Flutter is building or painting, when
  /// widgets may not be marked dirty. Wait for the frame to end in that case.
  void _notifyFromRive() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
      scheduler.ensureVisualUpdate();
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _rig?.dispose();
    _rig = null;
    super.dispose();
  }
}

/// The real Nova, backed by the bundled Rive file.
class _RiveNovaRig implements NovaRig {
  _RiveNovaRig._(this._file, this._controller);

  final rive.File _file;
  final rive.RiveWidgetController _controller;
  final _enums = <String, rive.ViewModelInstanceEnum>{};
  final _bools = <String, rive.ViewModelInstanceBoolean>{};
  final _numbers = <String, rive.ViewModelInstanceNumber>{};

  static Future<NovaRig> load() async {
    final init = await rive.RiveNative.init();
    final factory = switch (init) {
      rive.RiveNativeReady() => rive.Factory.rive,
      rive.RiveRendererUnavailable() => rive.Factory.flutter,
      rive.RiveNativeInitFailed(:final message) => throw NovaException(
        'Rive could not start: $message',
      ),
    };

    final file = await rive.File.asset(_asset, riveFactory: factory);
    if (file == null) {
      throw const NovaException('Could not read the Rive file "$_asset".');
    }

    final rive.RiveWidgetController controller;
    try {
      // Data binds here, in the constructor.
      controller = rive.RiveWidgetController(
        file,
        artboardSelector: rive.ArtboardSelector.byName(_artboard),
        stateMachineSelector: rive.StateMachineSelector.byName(_stateMachine),
      );
    } catch (_) {
      file.dispose();
      rethrow;
    }

    final rig = _RiveNovaRig._(file, controller);
    try {
      rig._bindProperties();
    } catch (_) {
      rig.dispose();
      rethrow;
    }
    return rig;
  }

  void _bindProperties() {
    final viewModel = _controller.viewModelInstance;
    if (viewModel == null) {
      throw const NovaException('The Rive file has no bound "$_viewModel".');
    }

    final missing = <String>[];
    void bind<T>(Map<String, T> into, String name, T? property) {
      if (property == null) {
        missing.add(name);
      } else {
        into[name] = property;
      }
    }

    for (final name in const [_expression, _fidget, _camera, _mouth]) {
      bind(_enums, name, viewModel.enumerator(name));
    }
    for (final name in const [_autoFidgets, _followPointer, _userVisible]) {
      bind(_bools, name, viewModel.boolean(name));
    }
    for (final name in const [
      _lookX,
      _lookY,
      _turnX,
      _mood,
      _smirk,
      _mouthOpen,
    ]) {
      bind(_numbers, name, viewModel.number(name));
    }

    if (missing.isNotEmpty) {
      throw NovaException(
        '"$_viewModel" is missing: ${missing.join(', ')}. '
        'Check the names in the Rive file.',
      );
    }
  }

  @override
  void setEnum(String property, String value) =>
      _enums[property]!.value = value;

  @override
  void setBool(String property, bool value) => _bools[property]!.value = value;

  @override
  void setNumber(String property, double value) =>
      _numbers[property]!.value = value;

  @override
  void listenEnum(String property, ValueChanged<String> onChanged) =>
      _enums[property]!.addListener(onChanged);

  @override
  Widget buildView() => rive.RiveWidget(
    controller: _controller,
    fit: rive.Fit.contain,
    alignment: Alignment.center,
  );

  /// We created the property handles, the controller and the file, so we
  /// release them, in that order. The controller releases its own artboard,
  /// state machine and view model instance.
  @override
  void dispose() {
    for (final property in [
      ..._enums.values,
      ..._bools.values,
      ..._numbers.values,
    ]) {
      property.dispose();
    }
    _controller.dispose();
    _file.dispose();
  }
}
