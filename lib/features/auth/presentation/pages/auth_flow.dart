import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import 'login_page.dart';
import 'signup_page.dart';
import 'welcome_page.dart';

enum _AuthScreen { welcome, login, signUp }

/// Welcome -> Login <-> Sign up. Uses simple state instead of pushed routes so
/// a successful login can replace the whole flow in one go.
class AuthFlow extends StatefulWidget {
  const AuthFlow({super.key});

  @override
  State<AuthFlow> createState() => _AuthFlowState();
}

class _AuthFlowState extends State<AuthFlow> {
  _AuthScreen _screen = _AuthScreen.welcome;

  void _go(_AuthScreen screen) {
    context.read<AuthBloc>().add(const AuthErrorDismissed());
    setState(() => _screen = screen);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: switch (_screen) {
        _AuthScreen.welcome => WelcomePage(
          key: const ValueKey('welcome'),
          onGetStarted: () => _go(_AuthScreen.signUp),
          onLogin: () => _go(_AuthScreen.login),
        ),
        _AuthScreen.login => LoginPage(
          key: const ValueKey('login'),
          onSignUpTap: () => _go(_AuthScreen.signUp),
        ),
        _AuthScreen.signUp => SignUpPage(
          key: const ValueKey('signup'),
          onLoginTap: () => _go(_AuthScreen.login),
        ),
      },
    );
  }
}
