import 'dart:async';

import 'package:flutter/foundation.dart';

enum MessageLevel { info, success, warning, error }

class AppMessage {
  AppMessage(this.id, this.text, this.level);
  final int id;
  final String text;
  final MessageLevel level;
}

/// Short messages for the user (answers of the server, notices, errors).
///
/// They are shown by the frame around every screen, below the status bar, and
/// disappear by themselves. At most [maxVisible] are kept; older ones make
/// room.
class Messenger extends ChangeNotifier {
  static const int maxVisible = 3;

  final List<AppMessage> _messages = [];
  final Map<int, Timer> _timers = {};
  int _nextId = 1;
  bool _disposed = false;

  List<AppMessage> get messages => List.unmodifiable(_messages);

  void show(String text, {MessageLevel level = MessageLevel.info}) {
    if (_disposed || text.trim().isEmpty) return;
    // The same text again only restarts its time.
    final same = _messages.where((m) => m.text == text && m.level == level).firstOrNull;
    if (same != null) {
      _arm(same);
      return;
    }
    final message = AppMessage(_nextId++, text, level);
    _messages.add(message);
    while (_messages.length > maxVisible) {
      _remove(_messages.first);
    }
    _arm(message);
    notifyListeners();
  }

  void info(String text) => show(text);
  void success(String text) => show(text, level: MessageLevel.success);
  void warning(String text) => show(text, level: MessageLevel.warning);
  void error(String text) => show(text, level: MessageLevel.error);

  void dismiss(int id) {
    final m = _messages.where((m) => m.id == id).firstOrNull;
    if (m == null) return;
    _remove(m);
    notifyListeners();
  }

  void _arm(AppMessage m) {
    _timers.remove(m.id)?.cancel();
    final seconds = switch (m.level) {
      MessageLevel.info || MessageLevel.success => 4,
      MessageLevel.warning => 7,
      MessageLevel.error => 9,
    };
    _timers[m.id] = Timer(Duration(seconds: seconds), () => dismiss(m.id));
  }

  void _remove(AppMessage m) {
    _timers.remove(m.id)?.cancel();
    _messages.remove(m);
  }

  @override
  void dispose() {
    _disposed = true;
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    super.dispose();
  }
}
