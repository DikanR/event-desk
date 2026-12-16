import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'common.dart';

class AccountPage extends StatefulWidget {
  final AttendanceApi api;
  const AccountPage(this.api, {super.key});
  @override
  State<AccountPage> createState() => _AccountState();
}

class _AccountState extends State<AccountPage> {
  final form = GlobalKey<FormState>();
  final ScrollController _scrollController = ScrollController();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false;
  bool busy = false;
  bool obscurePassword = true;
  String accountType = 'attendee';
  String? error;

  @override
  void dispose() {
    _scrollController.dispose();
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!form.currentState!.validate() || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.authenticate(register, {
        'email': email.text.trim(),
        'password': password.text,
        if (register) 'name': name.text.trim(),
        if (register) 'account_type': accountType,
      });
      TextInput.finishAutofillContext();
      HapticFeedback.lightImpact();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      HapticFeedback.mediumImpact();
      if (mounted) {
        setState(() {
          error = displayText(e, 'Authentication failed.');
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = register ? 'Create account' : 'Sign in';

    return PrimaryScrollController(
      controller: _scrollController,
      child: Title(
        title: '$title · Event Desk',
        color: colors.primary,
        child: Scaffold(
          appBar: AppBar(title: Text(title)),
          body: Form(
            key: form,
            child: Scrollbar(
              controller: _scrollController,
              child: ListView(
                controller: _scrollController,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  BottomPadding.of(context, minimum: 24),
                ),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              ExcludeSemantics(
                                child: CircleAvatar(
                                  radius: 22,
                                  backgroundColor: colors.primaryContainer,
                                  foregroundColor: colors.onPrimaryContainer,
                                  child: Icon(
                                    register
                                        ? Icons.person_add_outlined
                                        : Icons.confirmation_number_outlined,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      register
                                          ? 'Join Event Desk'
                                          : 'Welcome back',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      register
                                          ? 'Reserve seats or manage check-in with one account.'
                                          : 'Sign in to open your QR passes and events.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          AutofillGroup(
                            onDisposeAction: AutofillContextAction.cancel,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (register) ...[
                                  TextFormField(
                                    controller: name,
                                    maxLength: 50,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.deny(
                                        RegExp('[0-9]'),
                                      ),
                                      FilteringTextInputFormatter.deny(
                                        RegExp(r'^\s'),
                                      ),
                                      FilteringTextInputFormatter.deny(
                                        RegExp(r'\s\s'),
                                        replacementString: ' ',
                                      ),
                                    ],
                                    textCapitalization:
                                        TextCapitalization.words,
                                    keyboardType: TextInputType.name,
                                    autofillHints: const [AutofillHints.name],
                                    autocorrect: false,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Name',
                                      prefixIcon: Icon(Icons.person_outline),
                                      counterText: '',
                                    ),
                                    validator: (v) => v!.trim().isEmpty
                                        ? 'Enter your name'
                                        : null,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Account type',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 8),
                                  Material(
                                    color: colors.surfaceContainerLow,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      side: BorderSide(
                                        color: colors.outlineVariant.withValues(
                                          alpha: 0.75,
                                        ),
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: RadioGroup<String>(
                                      groupValue: accountType,
                                      onChanged: (value) {
                                        if (value == null) return;
                                        HapticFeedback.selectionClick();
                                        setState(() => accountType = value);
                                      },
                                      child: const Column(
                                        children: [
                                          RadioListTile<String>(
                                            value: 'attendee',
                                            title: Text('Attendee'),
                                            subtitle: Text(
                                              'Discover events and reserve a seat.',
                                            ),
                                          ),
                                          Divider(height: 1),
                                          RadioListTile<String>(
                                            value: 'organizer',
                                            title: Text('Organizer'),
                                            subtitle: Text(
                                              'Create events and manage check-in.',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                TextFormField(
                                  controller: email,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: register
                                      ? const [AutofillHints.email]
                                      : const [
                                          AutofillHints.username,
                                          AutofillHints.email,
                                        ],
                                  autocorrect: false,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    prefixIcon: Icon(Icons.mail_outline),
                                  ),
                                  validator: (v) => v!.contains('@')
                                      ? null
                                      : 'Enter your email address',
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: password,
                                  obscureText: obscurePassword,
                                  autocorrect: false,
                                  autofillHints: [
                                    register
                                        ? AutofillHints.newPassword
                                        : AutofillHints.password,
                                  ],
                                  textInputAction: TextInputAction.done,
                                  decoration: InputDecoration(
                                    labelText: 'Password',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      tooltip: obscurePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      icon: Icon(
                                        obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        setState(
                                          () => obscurePassword =
                                              !obscurePassword,
                                        );
                                      },
                                    ),
                                  ),
                                  validator: (v) => v!.isEmpty
                                      ? 'Enter your password'
                                      : register && v.length < 8
                                      ? 'Use at least 8 characters'
                                      : null,
                                  onFieldSubmitted: (_) => submit(),
                                ),
                              ],
                            ),
                          ),
                          if (error != null) ...[
                            const SizedBox(height: 16),
                            InlineMessageBanner(message: error!),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: busy ? null : submit,
                            child: Text(
                              busy
                                  ? 'Please wait…'
                                  : register
                                  ? 'Create account'
                                  : 'Sign in',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      register = !register;
                                      error = null;
                                    });
                                  },
                            child: Text(
                              register
                                  ? 'Already registered? Sign in'
                                  : 'Create an attendee account',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
