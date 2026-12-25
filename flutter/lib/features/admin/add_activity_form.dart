import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/admin_rules.dart';
import '../../domain/plan.dart';
import '../../theme.dart';
import 'activity_tile.dart';

class AddActivityForm extends StatefulWidget {
  const AddActivityForm({super.key, required this.onAdd});

  /// Receives an activity with an empty id; the controller assigns one.
  final ValueChanged<Activity> onAdd;

  @override
  State<AddActivityForm> createState() => _AddActivityFormState();
}

class _AddActivityFormState extends State<AddActivityForm> {
  final _name = TextEditingController();
  final _duration = TextEditingController();
  final _description = TextEditingController();
  final _sets = TextEditingController();
  final _reps = TextEditingController();
  final _weight = TextEditingController();
  ActivityType _type = ActivityType.exercise;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_name, _duration, _description, _sets, _reps, _weight]) {
      c.dispose();
    }
    super.dispose();
  }

  void _changeType(ActivityType type) {
    setState(() {
      _type = type;
      _duration.clear();
      _description.clear();
    });
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final exercise = _type == ActivityType.exercise;
    final learning = _type == ActivityType.learning;
    String? textOrNull(TextEditingController c) {
      final text = c.text.trim();
      return text.isEmpty ? null : text;
    }

    widget.onAdd(
      Activity(
        id: '',
        name: name,
        type: _type,
        duration: parseDurationField(_duration.text),
        sets: exercise ? parseSetsField(_sets.text) : null,
        reps: exercise ? textOrNull(_reps) : null,
        weight: exercise ? textOrNull(_weight) : null,
        description: learning ? textOrNull(_description) : null,
      ),
    );
    setState(() {
      _name.clear();
      _duration.clear();
      _description.clear();
      _sets.clear();
      _reps.clear();
      _weight.clear();
    });
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    border: const OutlineInputBorder(),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
  );

  @override
  Widget build(BuildContext context) {
    final apex = context.apexColors;
    final namePlaceholder = switch (_type) {
      ActivityType.exercise => 'e.g. Dumbbell Bicep Curl',
      ActivityType.learning => 'e.g. Learn proper posture',
      ActivityType.rest => 'Rest period',
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: apex.line, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add activity', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 140,
                  child: ActivityTypeDropdown(
                    value: _type,
                    onChanged: _changeType,
                  ),
                ),
                SizedBox(
                  width: 104,
                  child: TextField(
                    controller: _duration,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.end,
                    decoration: _decoration(
                      'Seconds',
                      hint: '$defaultActivityDuration',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: _decoration('Name', hint: namePlaceholder),
            ),
            if (_type == ActivityType.exercise) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 84,
                    child: TextField(
                      controller: _sets,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textAlign: TextAlign.end,
                      decoration: _decoration('Sets'),
                    ),
                  ),
                  SizedBox(
                    width: 104,
                    child: TextField(
                      controller: _reps,
                      textAlign: TextAlign.center,
                      decoration: _decoration('Reps', hint: 'e.g. 12'),
                    ),
                  ),
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: _weight,
                      textAlign: TextAlign.center,
                      decoration: _decoration('Weight', hint: 'e.g. 20 kg'),
                    ),
                  ),
                ],
              ),
            ],
            if (_type == ActivityType.learning) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _description,
                decoration: _decoration('Description', hint: 'Optional'),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _name.text.trim().isEmpty ? null : _submit,
                icon: const Icon(Icons.add),
                label: const Text('Add'),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
