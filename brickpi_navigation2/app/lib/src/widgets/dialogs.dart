import 'package:material_ui/material_ui.dart';

import '../api/robot_api.dart';
import '../generated/nav.pb.dart' as pb;
import 'app_scope.dart';

/// Asks a yes/no question. Returns true only when the user chose [yes].
Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? message,
  required String yes,
  String no = 'やめる',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: message == null ? null : Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(no)),
          FilledButton(
            style: danger
                ? FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError)
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(yes),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// Asks for a short text (a name). Returns it trimmed, or null when the user
/// gave up. With [allowEmpty] an empty answer is possible.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? message,
  String initial = '',
  String? hint,
  required String ok,
  bool allowEmpty = false,
  int maxLength = 30,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _PromptDialog(
      title: title,
      message: message,
      initial: initial,
      hint: hint,
      ok: ok,
      allowEmpty: allowEmpty,
      maxLength: maxLength,
    ),
  );
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.message,
    required this.initial,
    required this.hint,
    required this.ok,
    required this.allowEmpty,
    required this.maxLength,
  });

  final String title;
  final String? message;
  final String initial;
  final String? hint;
  final String ok;
  final bool allowEmpty;
  final int maxLength;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);
  bool _showError = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty && !widget.allowEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.message != null) ...[Text(widget.message!), const SizedBox(height: 12)],
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: widget.maxLength,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_showError) setState(() => _showError = false);
              },
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: widget.hint,
                errorText: _showError ? '名前を入力してください' : null,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('やめる')),
        FilledButton(onPressed: _submit, child: Text(widget.ok)),
      ],
    );
  }
}

/// Runs a call that answers with an `Ack` and tells the user the outcome:
/// the server's own sentence when it said no, [success] (or the server's
/// sentence) when it said yes, and the reason when it could not be reached.
/// Returns whether the server said yes.
///
/// With [announceSuccess] false a yes is not shown (for callers that tell the
/// user themselves, for example with a dialog).
Future<bool> runAck(
  AppServices services,
  Future<pb.Ack> Function() call, {
  String? success,
  bool announceSuccess = true,
}) async {
  try {
    final ack = await call();
    if (ack.ok) {
      final text = ack.message.isNotEmpty ? ack.message : success;
      if (announceSuccess && text != null && text.isNotEmpty) services.messenger.success(text);
      return true;
    }
    services.messenger.warning(ack.message.isEmpty ? 'いまはできません' : ack.message);
    return false;
  } on ApiException catch (e) {
    services.messenger.error(e.userMessage);
    return false;
  }
}

/// For screens with buttons that call the server: while one call is under
/// way, [busy] is true and further taps are ignored.
mixin BusyState<T extends StatefulWidget> on State<T> {
  bool _busy = false;

  bool get busy => _busy;

  Future<void> guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
