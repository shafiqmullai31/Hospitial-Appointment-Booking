import 'package:flutter/material.dart';

import '../utils/validators.dart';
import 'widgets.dart';

enum FieldType { text, email, phone, number, multiline, password, dropdown, multiSelect, toggle }

class Field {
  const Field(this.key, this.label,
      {this.type = FieldType.text, this.initial, this.required = true, this.options = const {}, this.validator});
  final String key;
  final String label;
  final FieldType type;
  final Object? initial;
  final bool required;
  final Map<Object, String> options; // value -> label
  final String? Function(String?)? validator;
}

/// Validated form used by every create/edit screen.
class FormPage extends StatefulWidget {
  const FormPage(
      {super.key, required this.title, required this.fields, required this.onSave, this.submitLabel = 'Save', this.success = 'Saved', this.popOnSuccess = true});
  final bool popOnSuccess; // false when onSave navigates itself
  final String title;
  final List<Field> fields;
  final Future<void> Function(Map<String, dynamic> values) onSave;
  final String submitLabel;
  final String success;

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  final _form = GlobalKey<FormState>();
  final _values = <String, dynamic>{};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      _values[f.key] = switch (f.type) {
        FieldType.toggle => f.initial ?? true,
        FieldType.multiSelect => <Object>{...(f.initial as Iterable<Object>? ?? const <Object>[])},
        FieldType.dropdown => f.options.containsKey(f.initial) ? f.initial : null,
        _ => '${f.initial ?? ''}',
      };
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    for (final f in widget.fields) {
      if (f.type == FieldType.multiSelect && f.required && (_values[f.key] as Set).isEmpty) {
        showMessage(context, 'Select at least one: ${f.label}');
        return;
      }
    }
    setState(() => _busy = true);
    final ok = await runAction(context, () => widget.onSave(_values), success: widget.success);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && widget.popOnSuccess && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  String? Function(String?)? _validator(Field f) {
    final base = f.validator ??
        switch (f.type) {
          FieldType.email => Validators.email,
          FieldType.phone => Validators.phone,
          FieldType.number => Validators.nonNegativeInt,
          _ => Validators.required,
        };
    return (v) => !f.required && (v == null || v.isEmpty) ? null : base(v);
  }

  Widget _build(Field f) {
    switch (f.type) {
      case FieldType.toggle:
        return SwitchListTile(
            title: Text(f.label), value: _values[f.key] as bool, onChanged: (v) => setState(() => _values[f.key] = v));
      case FieldType.dropdown:
        return DropdownButtonFormField<Object>(
          initialValue: _values[f.key] as Object?,
          isExpanded: true,
          decoration: InputDecoration(labelText: f.label),
          items: [for (final o in f.options.entries) DropdownMenuItem(value: o.key, child: Text(o.value))],
          validator: (v) => f.required && v == null ? 'Required' : null,
          onChanged: (v) => _values[f.key] = v,
        );
      case FieldType.multiSelect:
        final selected = _values[f.key] as Set<Object>;
        return InputDecorator(
          decoration: InputDecoration(labelText: f.label),
          child: f.options.isEmpty
              ? const Text('Nothing to choose yet')
              : Wrap(spacing: 8, children: [
                  for (final o in f.options.entries)
                    FilterChip(
                      label: Text(o.value),
                      selected: selected.contains(o.key),
                      onSelected: (on) => setState(() => on ? selected.add(o.key) : selected.remove(o.key)),
                    ),
                ]),
        );
      default:
        return TextFormField(
          initialValue: _values[f.key] as String,
          decoration: InputDecoration(labelText: f.label),
          obscureText: f.type == FieldType.password,
          maxLines: f.type == FieldType.multiline ? 3 : 1,
          keyboardType: switch (f.type) {
            FieldType.email => TextInputType.emailAddress,
            FieldType.phone => TextInputType.phone,
            FieldType.number => TextInputType.number,
            _ => null,
          },
          validator: _validator(f),
          onChanged: (v) => _values[f.key] = v,
        );
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(title: widget.title, children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final f in widget.fields) Padding(padding: const EdgeInsets.only(bottom: 14), child: _build(f)),
                const SizedBox(height: 6),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(widget.submitLabel),
                ),
              ]),
            ),
          ),
        ),
      ]);
}
