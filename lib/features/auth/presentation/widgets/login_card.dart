import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/auth/presentation/widgets/tv_text_field.dart';

enum LoginActiveField { email, password }

class LoginCard extends StatelessWidget {
  const LoginCard({
    super.key,
    required this.email,
    required this.password,
    required this.obscurePassword,
    required this.activeField,
    required this.loading,
    required this.emailFocusNode,
    required this.passwordFocusNode,
    required this.submitFocusNode,
    required this.onActivateEmail,
    required this.onActivatePassword,
    required this.onToggleObscurePassword,
    required this.onSubmit,
    this.errorMessage,
  });

  final String email;
  final String password;
  final bool obscurePassword;
  final LoginActiveField? activeField;
  final bool loading;
  final FocusNode emailFocusNode;
  final FocusNode passwordFocusNode;
  final FocusNode submitFocusNode;
  final VoidCallback onActivateEmail;
  final VoidCallback onActivatePassword;
  final VoidCallback onToggleObscurePassword;
  final VoidCallback onSubmit;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 368,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x26FFFFFF)),
      ),
      child: FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Iniciar sesión',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 14),
            if (errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.brand.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: AppColors.brand.withValues(alpha: 0.5)),
                ),
                child: Text(
                  errorMessage!,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            TvTextField(
              focusNode: emailFocusNode,
              label: 'Correo electrónico',
              value: email,
              hintText: 'Presiona OK para escribir tu correo',
              autofocus: true,
              isActive: activeField == LoginActiveField.email,
              onActivate: onActivateEmail,
            ),
            const SizedBox(height: 14),
            TvTextField(
              focusNode: passwordFocusNode,
              label: 'Contraseña',
              value: password,
              hintText: 'Presiona OK para escribir contraseña',
              obscureText: obscurePassword,
              isActive: activeField == LoginActiveField.password,
              onActivate: onActivatePassword,
              trailingIcon: obscurePassword
                  ? Icons.lock_outline_rounded
                  : Icons.lock_open_rounded,
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TvFocusable(
                ensureVisible: false,
                focusScale: 1.04,
                borderRadius: const BorderRadius.all(Radius.circular(8)),
                onSelect: onToggleObscurePassword,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 15,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        obscurePassword
                            ? 'Mostrar contraseña'
                            : 'Ocultar contraseña',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TvFocusable(
              key: const Key('login_submit_button'),
              focusNode: submitFocusNode,
              ensureVisible: false,
              onSelect: onSubmit,
              focusBorderColor: AppColors.textPrimary,
              borderRadius: const BorderRadius.all(Radius.circular(12)),
              focusScale: 1.03,
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: loading
                      ? AppColors.brand.withValues(alpha: 0.55)
                      : AppColors.brand,
                ),
                child: loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.textPrimary,
                        ),
                      )
                    : const Text(
                        'Iniciar sesión',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
