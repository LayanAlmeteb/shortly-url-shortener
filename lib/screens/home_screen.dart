import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/app_controller.dart';
import '../models/advanced_settings.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';
import '../widgets/advanced_settings_panel.dart';
import '../widgets/app_footer.dart';
import '../widgets/link_result_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _url = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _clickLimit = TextEditingController();
  bool _passwordEnabled = false;
  bool _expirationEnabled = false;
  bool _clickLimitEnabled = false;
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;
  ExpirationPreset _expirationPreset = ExpirationPreset.sevenDays;
  DateTime? _customExpiration;
  bool _submitted = false;

  @override
  void dispose() {
    _url.dispose();
    _password.dispose();
    _confirmation.dispose();
    _clickLimit.dispose();
    super.dispose();
  }

  bool get _isValid {
    if (Validators.url(_url.text) != null) return false;
    if (_passwordEnabled &&
        (Validators.newPassword(_password.text) != null ||
            Validators.confirmNewPassword(_password.text, _confirmation.text) !=
                null)) {
      return false;
    }
    if (_expirationEnabled &&
        _expirationPreset == ExpirationPreset.custom &&
        Validators.expiration(_customExpiration) != null) {
      return false;
    }
    if (_clickLimitEnabled && Validators.clickLimit(_clickLimit.text) != null) {
      return false;
    }
    return true;
  }

  AdvancedSettings get _settings => AdvancedSettings(
    passwordEnabled: _passwordEnabled,
    expirationEnabled: _expirationEnabled,
    expirationPreset: _expirationPreset,
    customExpiration: _customExpiration,
    clickLimitEnabled: _clickLimitEnabled,
    maxClicks: _clickLimitEnabled ? int.tryParse(_clickLimit.text) : null,
  );

  String get _summary {
    final parts = <String>[];
    if (_passwordEnabled) parts.add('Protected by password');
    if (_expirationEnabled) {
      if (_expirationPreset == ExpirationPreset.custom &&
          _customExpiration != null) {
        parts.add(
          'Expires ${DateFormat.yMMMd().add_jm().format(_customExpiration!)}',
        );
      } else {
        parts.add('Expires in ${_expirationPreset.label}');
      }
    }
    if (_clickLimitEnabled) parts.add('Maximum ${_clickLimit.text} clicks');
    return parts.isEmpty ? 'No advanced settings enabled' : parts.join(' · ');
  }

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!_isValid || !(_formKey.currentState?.validate() ?? false)) return;
    final success = await widget.controller.createLink(
      originalUrl: _url.text.trim(),
      settings: _settings,
      password: _passwordEnabled ? _password.text : null,
    );
    if (!mounted) return;
    if (success) {
      _password.clear();
      _confirmation.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Short link created successfully.')),
      );
    }
  }

  Future<void> _pickExpiration() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _customExpiration ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _customExpiration ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (time == null) return;
    setState(() {
      _customExpiration = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  void _changed() {
    setState(() {});
    if (_submitted) _formKey.currentState?.validate();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      appBar: AppBar(
        title: const Text('Shortly'),
        actions: [
          IconButton(
            key: const Key('home-help-support-button'),
            tooltip: 'Help & Support',
            onPressed: () => Navigator.pushNamed(context, '/support'),
            icon: const Icon(Icons.help_outline),
          ),
          IconButton(
            tooltip: 'History',
            onPressed: () => Navigator.pushNamed(context, '/history'),
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          return SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final horizontalPadding = constraints.maxWidth < 600
                          ? 16.0
                          : constraints.maxWidth < 1000
                          ? 24.0
                          : 32.0;
                      return DecoratedBox(
                        decoration: const BoxDecoration(color: AppColors.navy),
                        child: SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ColoredBox(
                                  color: AppColors.white,
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      horizontalPadding,
                                      20,
                                      horizontalPadding,
                                      20,
                                    ),
                                    child: Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 760,
                                        ),
                                        child: Form(
                                          key: _formKey,
                                          autovalidateMode: _submitted
                                              ? AutovalidateMode
                                                    .onUserInteraction
                                              : AutovalidateMode.disabled,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Text(
                                                'Short links, made simple',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .headlineMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                              const SizedBox(height: 8),
                                              const Text(
                                                'Paste a public web address. Add optional protection, expiration, or a click limit.',
                                              ),
                                              const SizedBox(height: 24),
                                              TextFormField(
                                                key: const Key('url-field'),
                                                controller: _url,
                                                keyboardType: TextInputType.url,
                                                textInputAction:
                                                    TextInputAction.done,
                                                autocorrect: false,
                                                decoration: const InputDecoration(
                                                  labelText: 'Long URL',
                                                  hintText:
                                                      'https://example.com/very/long/link',
                                                  prefixIcon: Icon(Icons.link),
                                                ),
                                                validator: (value) =>
                                                    Validators.url(value ?? ''),
                                                onChanged: (_) => _changed(),
                                                onFieldSubmitted: (_) {
                                                  if (_isValid &&
                                                      !widget
                                                          .controller
                                                          .isCreating) {
                                                    _submit();
                                                  }
                                                },
                                              ),
                                              const SizedBox(height: 16),
                                              AdvancedSettingsPanel(
                                                passwordEnabled:
                                                    _passwordEnabled,
                                                onPasswordEnabled: (value) {
                                                  setState(() {
                                                    _passwordEnabled = value;
                                                    if (!value) {
                                                      _password.clear();
                                                      _confirmation.clear();
                                                    }
                                                  });
                                                },
                                                passwordController: _password,
                                                confirmPasswordController:
                                                    _confirmation,
                                                obscurePassword:
                                                    _obscurePassword,
                                                obscureConfirmation:
                                                    _obscureConfirmation,
                                                onTogglePasswordVisibility:
                                                    () => setState(
                                                      () => _obscurePassword =
                                                          !_obscurePassword,
                                                    ),
                                                onToggleConfirmationVisibility:
                                                    () => setState(
                                                      () => _obscureConfirmation =
                                                          !_obscureConfirmation,
                                                    ),
                                                expirationEnabled:
                                                    _expirationEnabled,
                                                onExpirationEnabled: (value) =>
                                                    setState(
                                                      () => _expirationEnabled =
                                                          value,
                                                    ),
                                                expirationPreset:
                                                    _expirationPreset,
                                                onExpirationPreset: (value) {
                                                  if (value != null) {
                                                    setState(
                                                      () => _expirationPreset =
                                                          value,
                                                    );
                                                  }
                                                },
                                                customExpiration:
                                                    _customExpiration,
                                                onPickCustomExpiration:
                                                    _pickExpiration,
                                                clickLimitEnabled:
                                                    _clickLimitEnabled,
                                                onClickLimitEnabled: (value) {
                                                  setState(() {
                                                    _clickLimitEnabled = value;
                                                    if (!value) {
                                                      _clickLimit.clear();
                                                    }
                                                  });
                                                },
                                                clickLimitController:
                                                    _clickLimit,
                                                onChanged: _changed,
                                              ),
                                              const SizedBox(height: 12),
                                              Semantics(
                                                label:
                                                    'Enabled settings summary',
                                                child: Text(
                                                  _summary,
                                                  key: const Key(
                                                    'settings-summary',
                                                  ),
                                                  style: Theme.of(
                                                    context,
                                                  ).textTheme.bodySmall,
                                                ),
                                              ),
                                              const SizedBox(height: 16),
                                              FilledButton.icon(
                                                key: const Key(
                                                  'shorten-button',
                                                ),
                                                onPressed:
                                                    _isValid &&
                                                        !widget
                                                            .controller
                                                            .isCreating
                                                    ? _submit
                                                    : null,
                                                icon:
                                                    widget.controller.isCreating
                                                    ? const SizedBox.square(
                                                        dimension: 20,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                              color:
                                                                  Colors.white,
                                                            ),
                                                      )
                                                    : const Icon(
                                                        Icons.auto_awesome,
                                                      ),
                                                label: Text(
                                                  widget.controller.isCreating
                                                      ? 'Creating…'
                                                      : 'Shorten URL',
                                                ),
                                              ),
                                              if (widget.controller.errorMessage
                                                  case final message?) ...[
                                                const SizedBox(height: 16),
                                                _ErrorPanel(
                                                  message: message,
                                                  onRetry: _isValid
                                                      ? _submit
                                                      : null,
                                                  onDismiss: widget
                                                      .controller
                                                      .clearError,
                                                ),
                                              ] else if (widget
                                                      .controller
                                                      .lastCreated
                                                  case final link?) ...[
                                                const SizedBox(height: 20),
                                                LinkResultCard(
                                                  link: link,
                                                  onClear: widget
                                                      .controller
                                                      .clearResult,
                                                ),
                                                if (widget
                                                        .controller
                                                        .warningMessage
                                                    case final warning?) ...[
                                                  const SizedBox(height: 8),
                                                  _HistoryWarning(
                                                    message: warning,
                                                  ),
                                                ],
                                              ],
                                              const SizedBox(height: 20),
                                              OutlinedButton.icon(
                                                onPressed: () =>
                                                    Navigator.pushNamed(
                                                      context,
                                                      '/history',
                                                    ),
                                                icon: const Icon(Icons.history),
                                                label: const Text(
                                                  'View link history',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const AppFooter(),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({
    required this.message,
    required this.onRetry,
    required this.onDismiss,
  });
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('api-error-panel'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(message),
                  const SizedBox(height: 8),
                  if (onRetry case final retry?)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: retry,
                        child: const Text('Retry'),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      key: const Key('error-contact-support-link'),
                      onPressed: () => Navigator.pushNamed(context, '/support'),
                      style: TextButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.zero,
                      ),
                      child: const Text(
                        'Still having trouble? Contact support',
                        softWrap: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const Key('api-error-dismiss-button'),
              tooltip: 'Dismiss error',
              onPressed: onDismiss,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryWarning extends StatelessWidget {
  const _HistoryWarning({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Row(
        key: const Key('history-save-warning'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 18,
            color: Theme.of(context).colorScheme.secondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
