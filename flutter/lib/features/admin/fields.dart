import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/admin_rules.dart';

/// A text field whose content follows [value] when the draft changes from
/// outside (discard, reload) but is left alone while the user is typing.
class SyncedTextField extends StatefulWidget {
  const SyncedTextField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.hint,
    this.errorText,
    this.maxLines = 1,
    this.textAlign = TextAlign.start,
    this.textInputAction,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String label;
  final String? hint;
  final String? errorText;
  final int maxLines;
  final TextAlign textAlign;
  final TextInputAction? textInputAction;

  @override
  State<SyncedTextField> createState() => _SyncedTextFieldState();
}

class _SyncedTextFieldState extends State<SyncedTextField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(SyncedTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      maxLines: widget.maxLines,
      textAlign: widget.textAlign,
      textInputAction: widget.textInputAction,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        errorText: widget.errorText,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
      ),
    );
  }
}

/// Numeric field that keeps keystrokes local: valid numbers are committed as
/// they are typed, and on blur an invalid value snaps to [fallback] or, for an
/// optional field ([fallback] null), is cleared.
class NumericField extends StatefulWidget {
  const NumericField({
    super.key,
    required this.value,
    required this.fallback,
    required this.label,
    required this.onCommit,
    this.suffix,
  });

  final int? value;
  final int? fallback;
  final String label;
  final String? suffix;
  final ValueChanged<String> onCommit;

  @override
  State<NumericField> createState() => _NumericFieldState();
}

class _NumericFieldState extends State<NumericField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value?.toString() ?? '',
  );

  @override
  void didUpdateWidget(NumericField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _setText(widget.value?.toString() ?? '');
    }
  }

  void _setText(String text) {
    if (_controller.text == text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _handleChanged(String text) {
    final parsed = parseSetsField(text);
    if (parsed != null) widget.onCommit(parsed.toString());
  }

  void _handleFocusChange(bool focused) {
    if (focused) return;
    final parsed = parseSetsField(_controller.text);
    if (parsed != null) {
      _setText(parsed.toString());
      widget.onCommit(parsed.toString());
    } else if (widget.fallback == null) {
      _setText('');
      widget.onCommit('');
    } else {
      _setText(widget.fallback.toString());
      widget.onCommit(widget.fallback.toString());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: _handleFocusChange,
      child: TextField(
        controller: _controller,
        onChanged: _handleChanged,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.end,
        decoration: InputDecoration(
          labelText: widget.label,
          suffixText: widget.suffix,
          border: const OutlineInputBorder(),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 14,
          ),
        ),
      ),
    );
  }
}
