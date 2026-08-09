import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/advanced_settings.dart';
import '../utils/validators.dart';

class AdvancedSettingsPanel extends StatelessWidget {
  const AdvancedSettingsPanel({
    super.key,
    required this.passwordEnabled,
    required this.onPasswordEnabled,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.obscurePassword,
    required this.obscureConfirmation,
    required this.onTogglePasswordVisibility,
    required this.onToggleConfirmationVisibility,
    required this.expirationEnabled,
    required this.onExpirationEnabled,
    required this.expirationPreset,
    required this.onExpirationPreset,
    required this.customExpiration,
    required this.onPickCustomExpiration,
    required this.clickLimitEnabled,
    required this.onClickLimitEnabled,
    required this.clickLimitController,
    required this.onChanged,
  });

  final bool passwordEnabled;
  final ValueChanged<bool> onPasswordEnabled;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final bool obscurePassword;
  final bool obscureConfirmation;
  final VoidCallback onTogglePasswordVisibility;
  final VoidCallback onToggleConfirmationVisibility;
  final bool expirationEnabled;
  final ValueChanged<bool> onExpirationEnabled;
  final ExpirationPreset expirationPreset;
  final ValueChanged<ExpirationPreset?> onExpirationPreset;
  final DateTime? customExpiration;
  final VoidCallback onPickCustomExpiration;
  final bool clickLimitEnabled;
  final ValueChanged<bool> onClickLimitEnabled;
  final TextEditingController clickLimitController;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final password = passwordController.text;
    final confirmation = confirmPasswordController.text;
    final passwordTooShort =
        passwordEnabled &&
        password.isNotEmpty &&
        password.length < Validators.minimumNewPasswordLength;
    final passwordsMismatch =
        passwordEnabled && confirmation.isNotEmpty && password != confirmation;

    return Card(
      child: ExpansionTile(
        key: const Key('advanced-settings-tile'),
        initiallyExpanded: false,
        title: const Text(
          'Advanced Settings',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: const Text('Optional protection and usage controls'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          _SettingSwitch(
            title: 'Password Protection',
            subtitle: 'Visitors must enter a password before redirecting.',
            value: passwordEnabled,
            onChanged: onPasswordEnabled,
          ),
          if (passwordEnabled) ...[
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('password-field'),
              controller: passwordController,
              obscureText: obscurePassword,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Password',
                helperText:
                    'At least 10 characters. Never stored on this device.',
                suffixIcon: IconButton(
                  tooltip: obscurePassword ? 'Show password' : 'Hide password',
                  onPressed: onTogglePasswordVisibility,
                  icon: Icon(
                    obscurePassword ? Icons.visibility : Icons.visibility_off,
                  ),
                ),
              ),
              validator: (value) {
                final password = value ?? '';
                if (password.isNotEmpty &&
                    password.length < Validators.minimumNewPasswordLength) {
                  return null;
                }
                return Validators.newPassword(password);
              },
              onChanged: (_) => onChanged(),
            ),
            if (passwordTooShort)
              const _InlineValidationError(
                key: Key('password-minimum-length-error'),
                message: 'Password must be at least 10 characters.',
              ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('confirm-password-field'),
              controller: confirmPasswordController,
              obscureText: obscureConfirmation,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Confirm password',
                suffixIcon: IconButton(
                  tooltip: obscureConfirmation
                      ? 'Show password'
                      : 'Hide password',
                  onPressed: onToggleConfirmationVisibility,
                  icon: Icon(
                    obscureConfirmation
                        ? Icons.visibility
                        : Icons.visibility_off,
                  ),
                ),
              ),
              validator: (value) {
                final confirmation = value ?? '';
                if (confirmation.isNotEmpty &&
                    passwordController.text != confirmation) {
                  return null;
                }
                return Validators.confirmNewPassword(
                  passwordController.text,
                  confirmation,
                );
              },
              onChanged: (_) => onChanged(),
            ),
            if (passwordsMismatch)
              const _InlineValidationError(
                key: Key('confirm-password-mismatch-error'),
                message: 'Passwords do not match.',
              ),
          ],
          const Divider(height: 32),
          _SettingSwitch(
            title: 'Link Expiration',
            subtitle: 'Stop this link automatically at a chosen time.',
            value: expirationEnabled,
            onChanged: onExpirationEnabled,
          ),
          if (expirationEnabled) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<ExpirationPreset>(
              key: const Key('expiration-preset-field'),
              initialValue: expirationPreset,
              decoration: const InputDecoration(labelText: 'Expires after'),
              items: ExpirationPreset.values
                  .map(
                    (preset) => DropdownMenuItem(
                      value: preset,
                      child: Text(preset.label),
                    ),
                  )
                  .toList(),
              onChanged: onExpirationPreset,
            ),
            if (expirationPreset == ExpirationPreset.custom) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('custom-expiration-button'),
                onPressed: onPickCustomExpiration,
                icon: const Icon(Icons.event),
                label: Text(
                  customExpiration == null
                      ? 'Choose date and time'
                      : DateFormat.yMMMd().add_jm().format(customExpiration!),
                ),
              ),
              if (Validators.expiration(customExpiration) case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      error,
                      key: const Key('expiration-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
            ],
          ],
          const Divider(height: 32),
          _SettingSwitch(
            title: 'Click Limit',
            subtitle: 'Stop redirecting after a maximum number of visits.',
            value: clickLimitEnabled,
            onChanged: onClickLimitEnabled,
          ),
          if (clickLimitEnabled) ...[
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('click-limit-field'),
              controller: clickLimitController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Maximum clicks',
                helperText: 'Enter a positive whole number (minimum 1).',
              ),
              validator: (value) => Validators.clickLimit(value ?? ''),
              onChanged: (_) => onChanged(),
            ),
          ],
        ],
      ),
    );
  }
}

class _InlineValidationError extends StatelessWidget {
  const _InlineValidationError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          message,
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _SettingSwitch extends StatelessWidget {
  const _SettingSwitch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      value: value,
      onChanged: onChanged,
    );
  }
}
