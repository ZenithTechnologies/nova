import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../custom/nova_flow_menu.dart';
import '../models/nova_options.dart';
import '../services/nova_controller.dart';

/// Nova, full screen, with menus to try everything she can do.
class NovaPage extends StatefulWidget {
  const NovaPage({super.key, this.createController = NovaController.new});

  /// The page disposes the controller this returns.
  final NovaController Function() createController;

  @override
  State<NovaPage> createState() => _NovaPageState();
}

class _NovaPageState extends State<NovaPage> {
  // The artboard's own background, so the letterboxing does not show.
  static const _background = Color(0xFF282828);

  late final NovaController _nova = widget.createController();

  @override
  void initState() {
    super.initState();
    _nova.load();
  }

  @override
  void dispose() {
    _nova.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _background,
        body: ListenableBuilder(
          listenable: _nova,
          builder: (context, _) => switch (_nova.status) {
            NovaStatus.loading => const Center(
              child: CircularProgressIndicator(
                color: Colors.white,
                semanticsLabel: 'Loading Nova',
              ),
            ),
            NovaStatus.error => _ErrorView(_nova.errorMessage!),
            NovaStatus.ready => Stack(
              fit: StackFit.expand,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    void follow(PointerEvent touch) => _nova.followTouch(
                      touch.localPosition.dx / constraints.maxWidth * 2 - 1,
                    );
                    return Listener(
                      onPointerDown: follow,
                      onPointerMove: follow,
                      onPointerUp: (_) => _nova.endTouch(),
                      onPointerCancel: (_) => _nova.endTouch(),
                      child: _nova.buildView(),
                    );
                  },
                ),
                NovaFlowMenu(categories: _categories(), toggles: _toggles()),
              ],
            ),
          },
        ),
      ),
    );
  }

  List<NovaMenuCategory> _categories() => [
    NovaMenuCategory(
      title: 'Expressions',
      icon: Icons.mood_rounded,
      items: [
        for (final expression in NovaExpression.values)
          NovaMenuItem(
            label: expression.label,
            active: _nova.expression == expression,
            onTap: () => _nova.setExpression(expression),
          ),
      ],
    ),
    NovaMenuCategory(
      title: 'Actions',
      icon: Icons.waving_hand_rounded,
      items: [
        for (final fidget in NovaFidget.playable)
          NovaMenuItem(
            label: fidget.label,
            active: _nova.fidget == fidget,
            onTap: () => _nova.playFidget(fidget),
          ),
      ],
    ),
    NovaMenuCategory(
      title: 'Camera',
      icon: Icons.photo_camera_rounded,
      items: [
        for (final camera in NovaCamera.values)
          NovaMenuItem(
            label: camera.label,
            active: _nova.camera == camera,
            onTap: () => _nova.setCamera(camera),
          ),
      ],
    ),
  ];

  List<NovaMenuToggle> _toggles() => [
    NovaMenuToggle(
      label: 'Follow My Finger',
      value: _nova.followPointer,
      onChanged: _nova.setFollowPointer,
    ),
    NovaMenuToggle(
      label: 'Auto Fidgets',
      value: _nova.autoFidgets,
      onChanged: _nova.setAutoFidgets,
    ),
  ];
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
