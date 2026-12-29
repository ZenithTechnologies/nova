import 'package:flutter/material.dart';
import 'package:frontend/services/nova_controller.dart';

/// Records every write, in order, and lets a test speak for the Rive file.
class FakeRig implements NovaRig {
  final writes = <String>[];
  final listeners = <String, ValueChanged<String>>{};
  int touches = 0;
  bool disposed = false;

  @override
  void setEnum(String property, String value) => writes.add('$property=$value');
  @override
  void setBool(String property, bool value) => writes.add('$property=$value');
  @override
  void setNumber(String property, double value) =>
      writes.add('$property=$value');
  @override
  void listenEnum(String property, ValueChanged<String> onChanged) =>
      listeners[property] = onChanged;
  @override
  Widget buildView() => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (_) => touches++,
    child: const SizedBox.expand(),
  );
  @override
  void dispose() => disposed = true;
}
