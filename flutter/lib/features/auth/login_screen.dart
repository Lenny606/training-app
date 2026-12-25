import 'package:flutter/material.dart';

import '../../data/auth_service.dart';
import 'auth_form.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({
    super.key,
    required this.auth,
    required this.onShowRegister,
  });

  final AuthService auth;
  final VoidCallback onShowRegister;

  @override
  Widget build(BuildContext context) {
    return AuthForm(
      title: 'Sign in',
      submitLabel: 'Sign in',
      onSubmit: auth.login,
      footerPrompt: 'No account yet?',
      footerLinkLabel: 'Create one',
      onFooterTap: onShowRegister,
    );
  }
}
