import 'package:flutter/material.dart';

import 'api.dart';

class AccountPage extends StatefulWidget {
  final AttendanceApi api;
  const AccountPage(this.api, {super.key});
  @override
  State<AccountPage> createState() => _AccountState();
}

class _AccountState extends State<AccountPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController();
  bool register = false, busy = false;
  String accountType = 'attendee';
  String? error;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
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
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(register ? 'Create account' : 'Sign in')),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (register)
            TextFormField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) => v!.trim().isEmpty ? 'Enter your name' : null,
            ),
          if (register) ...[
            const SizedBox(height: 16),
            Text(
              'Account type',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            RadioGroup<String>(
              groupValue: accountType,
              onChanged: (value) => setState(() => accountType = value!),
              child: const Column(
                children: [
                  RadioListTile<String>(
                    value: 'attendee',
                    title: Text('Attendee'),
                    subtitle: Text('Discover events and reserve a seat.'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  RadioListTile<String>(
                    value: 'organizer',
                    title: Text('Organizer'),
                    subtitle: Text('Create events and manage check-in.'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ],
          TextFormField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
            validator: (v) =>
                v!.contains('@') ? null : 'Enter your email address',
          ),
          TextFormField(
            controller: password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
            validator: (v) => v!.isEmpty
                ? 'Enter your password'
                : register && v.length < 8
                ? 'Use at least 8 characters'
                : null,
            onFieldSubmitted: (_) => submit(),
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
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
          TextButton(
            onPressed: busy
                ? null
                : () => setState(() {
                    register = !register;
                    error = null;
                  }),
            child: Text(
              register
                  ? 'Already registered? Sign in'
                  : 'Create an attendee account',
            ),
          ),
        ],
      ),
    ),
  );
}
