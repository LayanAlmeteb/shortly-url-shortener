import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';
import '../utils/password_verifier.dart';
import '../utils/short_code.dart';
import '../utils/validators.dart';

typedef DestinationLauncher = Future<bool> Function(Uri destination);

class UnlockPage extends StatefulWidget {
  const UnlockPage({
    super.key,
    required this.api,
    required this.code,
    this.destinationLauncher,
  });

  final ApiService api;
  final String? code;
  final DestinationLauncher? destinationLauncher;

  @override
  State<UnlockPage> createState() => _UnlockPageState();
}

class _UnlockPageState extends State<UnlockPage> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _hasValidCode => ShortCode.isCanonical(widget.code);

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<bool> _launchDestination(Uri destination) {
    if (widget.destinationLauncher case final launcher?) {
      return launcher(destination);
    }
    return launchUrl(destination, webOnlyWindowName: '_self');
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_hasValidCode) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final destination = await widget.api.unlockLink(
        code: widget.code!,
        passwordVerifier: PasswordVerifier.create(_password.text),
      );
      if (!mounted) return;
      final opened = await _launchDestination(destination);
      if (!opened && mounted) {
        setState(() => _errorMessage = 'Could not open the destination.');
      }
    } on AppException catch (error) {
      if (!mounted) return;
      final normalizedMessage = error.message.toLowerCase();
      final isPasswordError =
          normalizedMessage == 'incorrect password.' ||
          normalizedMessage == 'password required.';
      setState(() {
        _errorMessage = isPasswordError
            ? 'Incorrect password. Please try again.'
            : error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Check your internet connection and try again.';
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shortly')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 32,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Icon(Icons.lock_outline, size: 44),
                              const SizedBox(height: 16),
                              Text(
                                'Password required',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _hasValidCode
                                    ? 'This link is protected. Enter its password to continue.'
                                    : 'This unlock link is invalid or incomplete.',
                                textAlign: TextAlign.center,
                              ),
                              if (_hasValidCode) ...[
                                const SizedBox(height: 24),
                                TextFormField(
                                  key: const Key('unlock-password-field'),
                                  controller: _password,
                                  obscureText: _obscurePassword,
                                  enableSuggestions: false,
                                  autocorrect: false,
                                  autofocus: true,
                                  textInputAction: TextInputAction.done,
                                  decoration: InputDecoration(
                                    labelText: 'Password',
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility
                                            : Icons.visibility_off,
                                      ),
                                    ),
                                  ),
                                  validator: (value) =>
                                      Validators.password(value ?? ''),
                                  onFieldSubmitted: (_) => _submit(),
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  key: const Key('unlock-continue-button'),
                                  onPressed: _isSubmitting ? null : _submit,
                                  icon: _isSubmitting
                                      ? const SizedBox.square(
                                          dimension: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.lock_open),
                                  label: Text(
                                    _isSubmitting ? 'Checking…' : 'Continue',
                                  ),
                                ),
                              ],
                              if (_errorMessage case final message?) ...[
                                const SizedBox(height: 16),
                                Text(
                                  message,
                                  key: const Key('unlock-error-message'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
