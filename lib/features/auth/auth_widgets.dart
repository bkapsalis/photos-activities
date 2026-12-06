import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The password box on the sign-in and register screens, with an eye button
/// at its end that shows what has been typed, so a mistyped password can be
/// checked before it is sent.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;

  const PasswordField({super.key, required this.controller});

  static const showTooltip = 'Show password';
  static const hideTooltip = 'Hide password';

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: !_visible,
      // Shown or not, a password is never offered to the keyboard's
      // suggestions, which would remember it.
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: 'Password',
        prefixIcon: const Icon(Icons.lock_outline),
        // The icon is what a tap will do: an open eye to show, a crossed-out
        // one to hide again.
        suffixIcon: IconButton(
          icon: Icon(
            _visible
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
          tooltip: _visible
              ? PasswordField.hideTooltip
              : PasswordField.showTooltip,
          onPressed: () => setState(() => _visible = !_visible),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: AppColors.surface,
      ),
    );
  }
}
