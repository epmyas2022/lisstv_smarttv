import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/error/app_failure.dart';
import 'package:lisstv_smarttv/core/widgets/input/tv_onscreen_keyboard.dart';
import 'package:lisstv_smarttv/core/widgets/layout/brand_logo.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/auth/presentation/widgets/login_backdrop.dart';
import 'package:lisstv_smarttv/features/auth/presentation/widgets/login_card.dart';
import 'package:material_ui/material_ui.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final FocusNode _emailFocusNode = FocusNode(debugLabel: 'login_email');
  final FocusNode _passwordFocusNode = FocusNode(debugLabel: 'login_password');
  final FocusNode _submitFocusNode = FocusNode(debugLabel: 'login_submit');
  final FocusNode _keyboardFirstKeyNode = FocusNode(
    debugLabel: 'login_keyboard_first',
  );

  String _email = '';
  String _password = '';
  bool _obscurePassword = true;
  LoginActiveField? _activeField;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _submitFocusNode.dispose();
    _keyboardFirstKeyNode.dispose();
    super.dispose();
  }

  void _openKeyboardFor(LoginActiveField field) {
    setState(() => _activeField = field);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _keyboardFirstKeyNode.canRequestFocus) {
        _keyboardFirstKeyNode.requestFocus();
      }
    });
  }

  void _closeKeyboardToField() {
    final target = _activeField == LoginActiveField.password
        ? _passwordFocusNode
        : _emailFocusNode;
    setState(() => _activeField = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && target.canRequestFocus) {
        target.requestFocus();
      }
    });
  }

  void _onKeyboardChar(String char) {
    if (_activeField == LoginActiveField.email) {
      setState(() => _email = '$_email$char');
    } else if (_activeField == LoginActiveField.password) {
      setState(() => _password = '$_password$char');
    }
  }

  void _onKeyboardBackspace() {
    if (_activeField == LoginActiveField.email && _email.isNotEmpty) {
      setState(() => _email = _email.substring(0, _email.length - 1));
    } else if (_activeField == LoginActiveField.password &&
        _password.isNotEmpty) {
      setState(() => _password = _password.substring(0, _password.length - 1));
    }
  }

  void _onKeyboardClear() {
    if (_activeField == LoginActiveField.email) {
      setState(() => _email = '');
    } else if (_activeField == LoginActiveField.password) {
      setState(() => _password = '');
    }
  }

  void _onKeyboardSubmit() {
    if (_activeField == LoginActiveField.email) {
      setState(() => _activeField = LoginActiveField.password);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _keyboardFirstKeyNode.canRequestFocus) {
          _keyboardFirstKeyNode.requestFocus();
        }
      });
      return;
    }
    setState(() => _activeField = null);
    if (_email.trim().isNotEmpty && _password.isNotEmpty) {
      _submit();
    } else if (_submitFocusNode.canRequestFocus) {
      _submitFocusNode.requestFocus();
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final email = _email.trim();
    if (email.isEmpty || _password.isEmpty) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(email, _password);
    } on AppFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Ocurrió un error al iniciar sesión');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _activeField == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _activeField != null) {
          _closeKeyboardToField();
        }
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const LoginBackdrop(),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppConfig.tvOverscanHorizontal,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BrandLogo(height: 38),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              LoginCard(
                                email: _email,
                                password: _password,
                                obscurePassword: _obscurePassword,
                                activeField: _activeField,
                                loading: _submitting,
                                errorMessage: _error,
                                emailFocusNode: _emailFocusNode,
                                passwordFocusNode: _passwordFocusNode,
                                submitFocusNode: _submitFocusNode,
                                onActivateEmail: () =>
                                    _openKeyboardFor(LoginActiveField.email),
                                onActivatePassword: () =>
                                    _openKeyboardFor(LoginActiveField.password),
                                onToggleObscurePassword: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                onSubmit: _submit,
                              ),
                              if (_activeField != null) ...[
                                const SizedBox(width: 20),
                                Flexible(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 440,
                                    ),
                                    child: TvOnscreenKeyboard(
                                      firstKeyFocusNode: _keyboardFirstKeyNode,
                                      isEmail: _activeField ==
                                          LoginActiveField.email,
                                      submitLabel: _activeField ==
                                              LoginActiveField.email
                                          ? 'Siguiente'
                                          : 'Iniciar sesión',
                                      onChar: _onKeyboardChar,
                                      onBackspace: _onKeyboardBackspace,
                                      onClear: _onKeyboardClear,
                                      onSubmit: _onKeyboardSubmit,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
