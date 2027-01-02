import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Standard PIN / password field with show-hide eye, used everywhere.
class TmgPinField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final int? maxLength;
  final bool digitsOnly;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final String? Function(String?)? validator;
  final bool autofocus;
  const TmgPinField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.maxLength,
    this.digitsOnly = true,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.onChanged,
    this.validator,
    this.autofocus = false,
  });
  @override
  State<TmgPinField> createState() => _TmgPinFieldState();
}

class _TmgPinFieldState extends State<TmgPinField> {
  bool _visible = false;
  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: !_visible,
      autofocus: widget.autofocus,
      maxLength: widget.maxLength,
      keyboardType: widget.digitsOnly
          ? TextInputType.number
          : TextInputType.visiblePassword,
      textInputAction: widget.textInputAction,
      inputFormatters: widget.digitsOnly
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      onFieldSubmitted: widget.onSubmitted,
      onChanged: widget.onChanged,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        counterText: '',
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _visible ? 'Hide' : 'Show',
          icon: Icon(
            _visible
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
          onPressed: () => setState(() => _visible = !_visible),
        ),
      ),
    );
  }
}
