import 'package:flutter/material.dart';

import '../data/api_exception.dart';
import '../domain/plan.dart';
import 'auth_image.dart';

const _reasons = {
  'sexual': 'Sexual content',
  'violent': 'Violence or gore',
  'hateful': 'Hate or harassment',
  'misleading': 'Dangerous or misleading exercise',
  'other': 'Something else',
};

Future<void> showReportImageDialog(
  BuildContext context, {
  required Media media,
  required ReportMedia report,
}) => showDialog<void>(
  context: context,
  builder: (context) => ReportImageDialog(media: media, report: report),
);

class ReportImageDialog extends StatefulWidget {
  const ReportImageDialog({
    super.key,
    required this.media,
    required this.report,
  });

  final Media media;
  final ReportMedia report;

  @override
  State<ReportImageDialog> createState() => _ReportImageDialogState();
}

class _ReportImageDialogState extends State<ReportImageDialog> {
  final _details = TextEditingController();
  String? _reason;
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason;
    if (_busy || reason == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await widget.report(widget.media, reason, _details.text.trim());
    } on NetworkException {
      error =
          'Could not reach the server. Check your connection and try again.';
    } on ApiException catch (e) {
      error = e.message;
    } on Object {
      error = 'Could not send the report.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _sent = error == null;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final buttonStyle = TextButton.styleFrom(minimumSize: const Size(48, 48));
    if (_sent) {
      return AlertDialog(
        title: const Text('Report sent'),
        content: Semantics(
          liveRegion: true,
          child: const Text(
            'Thank you. We will review the image. You can remove it from the '
            'activity in Administration.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: buttonStyle,
            child: const Text('Close'),
          ),
        ],
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      title: const Text('Report AI image'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('What is wrong with this image?'),
          const SizedBox(height: 8),
          RadioGroup<String>(
            groupValue: _reason,
            onChanged: (value) => setState(() => _reason = value),
            child: Column(
              children: [
                for (final MapEntry(:key, :value) in _reasons.entries)
                  RadioListTile<String>(
                    value: key,
                    enabled: !_busy,
                    title: Text(value),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _details,
            readOnly: _busy,
            maxLength: 1000,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Details (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Text(_error!, style: TextStyle(color: scheme.error)),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: buttonStyle,
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy || _reason == null ? null : _submit,
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          child: Text(_busy ? 'Sending…' : 'Send report'),
        ),
      ],
    );
  }
}
