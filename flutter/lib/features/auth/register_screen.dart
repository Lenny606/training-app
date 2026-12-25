import 'package:flutter/material.dart';

import '../../data/auth_service.dart';
import 'auth_form.dart';

class RegisterScreen extends StatelessWidget {
  const RegisterScreen({
    super.key,
    required this.auth,
    required this.onShowLogin,
  });

  final AuthService auth;
  final VoidCallback onShowLogin;

  @override
  Widget build(BuildContext context) {
    return AuthForm(
      title: 'Create account',
      submitLabel: 'Create account',
      onSubmit: auth.register,
      footerPrompt: 'Already have an account?',
      footerLinkLabel: 'Sign in',
      onFooterTap: onShowLogin,
      register: true,
    );
  }
}
