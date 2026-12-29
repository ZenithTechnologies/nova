import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../custom/nova_caption.dart';
import '../custom/nova_settings_sheet.dart';
import '../custom/nova_stage.dart';
import '../custom/nova_style.dart';
import '../models/nova_options.dart';
import '../services/nova_controller.dart';
import '../speech/mouth_player.dart';
import '../speech/text_to_mouth.dart';

const _samples = [
  "Hi, I'm Nova! What are we building today?",
  'Bob and Pam make maple muffins.',
  'Five very funny foxes found the river.',
  'Oh no, who moved the blue moon?',
];

/// Type a sentence and Nova silently mouths it.
class NovaPage extends StatefulWidget {
  const NovaPage({super.key, this.createController = NovaController.new});

  /// The page disposes the controller this returns.
  final NovaController Function() createController;

  @override
  State<NovaPage> createState() => _NovaPageState();
}

class _NovaPageState extends State<NovaPage>
    with SingleTickerProviderStateMixin {
  static const _topBarHeight = 56.0;

  late final NovaController _nova = widget.createController();
  late final MouthPlayer _player;
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _speed = ValueNotifier<double>(1);

  /// Built once, so mouth changes never rebuild the Rive view.
  Widget? _view;

  /// What the caption shows, and what a new speed is applied to.
  String _sentence = '';
  List<String> _words = const [];
  List<(int, int)> _captionPages = const [];
  bool _nothingToSay = false;
  bool _settingsOpen = false;

  @override
  void initState() {
    super.initState();
    _player = MouthPlayer(vsync: this, onMouth: _nova.setMouth);
    _nova.load();
  }

  @override
  void dispose() {
    // Before Nova, so her mouth is left at rest.
    _player.dispose();
    _nova.dispose();
    _input.dispose();
    _inputFocus.dispose();
    _speed.dispose();
    super.dispose();
  }

  void _say(String text) {
    if (text.trim().isEmpty) return;
    final cues = textToMouthCues(text, speed: _speed.value);
    setState(() {
      _nothingToSay = cues.isEmpty;
      _sentence = text;
      _words = splitWords(text);
      _captionPages = captionPages(_words);
    });
    _nova.setMouthOpen(0);
    _player.play(cues);
  }

  void _send() {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    _input.clear();
    _inputFocus.unfocus();
    _say(text);
  }

  void _replay() {
    _nova.setMouthOpen(0);
    _player.replay();
  }

  void _setSpeed(double speed) {
    _speed.value = speed;
    _player.retime(textToMouthCues(_sentence, speed: speed));
  }

  Future<void> _openSettings(double height) async {
    _inputFocus.unfocus();
    setState(() => _settingsOpen = true);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF211E33),
      barrierColor: Colors.transparent,
      barrierLabel: 'Close settings',
      isScrollControlled: true,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => SizedBox(
        height: height,
        child: NovaSettingsSheet(
          nova: _nova,
          player: _player,
          speed: _speed,
          onSpeedChanged: _setSpeed,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _settingsOpen = false);
    // Undo whatever was being tried out.
    _nova.setMouthOpen(0);
    if (!_player.isPlaying) _nova.setMouth(NovaMouth.rest);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: NovaColors.background,
        // The page makes room for the keyboard itself.
        resizeToAvoidBottomInset: false,
        body: ListenableBuilder(
          listenable: _nova,
          builder: (context, _) => switch (_nova.status) {
            NovaStatus.loading => const Center(
              child: CircularProgressIndicator(
                color: NovaColors.orange,
                semanticsLabel: 'Loading Nova',
              ),
            ),
            NovaStatus.error => _ErrorView(_nova.errorMessage!),
            NovaStatus.ready => _buildReady(context),
          },
        ),
      ),
    );
  }

  Widget _buildReady(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final safe = MediaQuery.viewPaddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final sheetHeight = math.min(screen.height * 0.5, 400 + safe.bottom);
    final typing = keyboard > 0;
    // While typing, small screens keep the space for her face.
    final roomForCaption =
        !typing || screen.height - safe.vertical - keyboard > 400;
    final bottom = _settingsOpen
        ? sheetHeight
        : math.max(keyboard, safe.bottom);

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        padding: EdgeInsets.only(top: safe.top, bottom: bottom),
        child: Column(
          children: [
            _buildTopBar(sheetHeight),
            Expanded(
              child: GestureDetector(
                onTap: _inputFocus.unfocus,
                child: NovaStage(
                  camera: _nova.camera,
                  fullHeight:
                      screen.height - safe.vertical - _topBarHeight - 210,
                  child: _view ??= Semantics(
                    image: true,
                    label: 'Nova',
                    child: _nova.buildView(),
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: _player,
              builder: (context, _) => Column(
                children: [
                  if (!typing || (roomForCaption && _player.isPlaying))
                    _buildCaption(),
                  if (!_settingsOpen) ...[
                    if (!typing) _buildSamples(),
                    _buildComposer(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(double sheetHeight) {
    return SizedBox(
      height: _topBarHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            // Balances the button, to centre the switch.
            const SizedBox(width: 48),
            Expanded(
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 252),
                  decoration: BoxDecoration(
                    color: NovaColors.purple.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      for (final camera in NovaCamera.values)
                        Expanded(
                          child: NovaPill(
                            label: camera == NovaCamera.full
                                ? 'Full'
                                : camera.label,
                            color: Colors.transparent,
                            selected: _nova.camera == camera,
                            onTap: () => _nova.setCamera(camera),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            NovaIconButton(
              icon: Icons.tune_rounded,
              label: 'Settings',
              onPressed: () => _openSettings(sheetHeight),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCaption() {
    final canReplay = _player.canReplay && !_player.isPlaying;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        // Three lines, so she does not move when the text changes.
        height: MediaQuery.textScalerOf(context).scale(18) * 1.3 * 3 + 4,
        child: Row(
          children: [
            const SizedBox(width: 48),
            Expanded(
              child: Center(
                child: _nothingToSay
                    ? const Text(
                        'I can only mouth English words and numbers.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: NovaColors.dimText),
                      )
                    : NovaCaption(
                        words: _words,
                        pages: _captionPages,
                        wordIndex: _player.wordIndex,
                      ),
              ),
            ),
            SizedBox(
              width: 48,
              child: canReplay
                  ? NovaIconButton(
                      icon: Icons.replay_rounded,
                      label: 'Replay',
                      color: Colors.transparent,
                      iconColor: NovaColors.blue,
                      onPressed: _replay,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSamples() {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        itemCount: _samples.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, index) => NovaPill(
          label: _samples[index],
          color: NovaColors.purple.withValues(alpha: 0.6),
          onTap: () => _say(_samples[index]),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return Padding(
      // Keeps the text box, and so the keyboard, when what is above it goes.
      key: const ValueKey('composer'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: NovaColors.purple,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                focusNode: _inputFocus,
                minLines: 1,
                maxLines: 3,
                // Not multiline, which would replace the send key with return.
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _send(),
                cursorColor: NovaColors.orange,
                style: const TextStyle(color: NovaColors.text, fontSize: 16),
                decoration: const InputDecoration(
                  hintText: 'Type something for Nova to say',
                  hintMaxLines: 1,
                  hintStyle: TextStyle(color: NovaColors.dimText),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.fromLTRB(20, 16, 8, 16),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(4),
              child: _player.isPlaying
                  ? NovaIconButton(
                      icon: Icons.stop_rounded,
                      label: 'Stop',
                      color: NovaColors.blue,
                      iconColor: NovaColors.ink,
                      onPressed: _player.stop,
                    )
                  : ValueListenableBuilder(
                      valueListenable: _input,
                      builder: (context, value, _) {
                        final empty = value.text.trim().isEmpty;
                        return NovaIconButton(
                          icon: Icons.arrow_upward_rounded,
                          label: 'Send',
                          color: empty
                              ? const Color(0xFF4A4370)
                              : NovaColors.orange,
                          iconColor: empty
                              ? NovaColors.dimText
                              : NovaColors.ink,
                          onPressed: empty ? null : _send,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Text(
                'Nova could not load',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
