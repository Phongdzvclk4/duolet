import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/firebase_providers.dart';
import '../data/auth_repository.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _register = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() => _busy = true);
    try {
      final repository = ref.read(authRepositoryProvider);
      if (_register) {
        await repository.register(_email.text, _password.text);
      } else {
        await repository.signIn(_email.text, _password.text);
      }
      // GoRouter reacts to authStateChanges; no manual navigation here.
    } on FirebaseAuthException catch (error) {
      final message = switch (error.code) {
        'email-already-in-use' => 'Email này đã được sử dụng.',
        'invalid-email' => 'Email không hợp lệ.',
        'weak-password' => 'Hãy chọn mật khẩu mạnh hơn.',
        'invalid-credential' ||
        'user-not-found' ||
        'wrong-password' => 'Email hoặc mật khẩu chưa đúng.',
        'network-request-failed' => 'Không có kết nối mạng. Hãy thử lại.',
        'too-many-requests' => 'Bạn thao tác quá nhanh. Hãy thử lại sau.',
        'operation-not-allowed' =>
          'Cần bật Email/Password trong Firebase Console.',
        _ => 'Không thể đăng nhập. Vui lòng thử lại.',
      };
      _showError(message);
    } catch (_) {
      _showError('Không thể kết nối. Kiểm tra cấu hình và thử lại.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gần nhau')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.favorite, size: 64, color: Color(0xFFBA4D67)),
                const SizedBox(height: 24),
                Text(
                  _register ? 'Bắt đầu câu chuyện của bạn' : 'Chào bạn trở lại',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 12),
                if (demoMode) ...[
                  const Text(
                    'Bản local chưa kết nối tài khoản. Bạn có thể chơi mini-game ngay.',
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => context.go('/'),
                    child: const Text('Khám phá bản local'),
                  ),
                ] else ...[
                  AutofillGroup(
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _email,
                          enabled: !_busy,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(labelText: 'Email'),
                          validator: (value) =>
                              value != null &&
                                  RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                      .hasMatch(value.trim())
                              ? null
                              : 'Nhập email hợp lệ.',
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _password,
                          enabled: !_busy,
                          obscureText: true,
                          autofillHints: [
                            _register
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Mật khẩu',
                          ),
                          validator: (value) =>
                              value != null && value.length >= 6
                              ? null
                              : 'Mật khẩu có ít nhất 6 ký tự.',
                          onFieldSubmitted: (_) => _submit(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_register ? 'Tạo tài khoản' : 'Đăng nhập'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _register = !_register),
                    child: Text(
                      _register
                          ? 'Đã có tài khoản? Đăng nhập'
                          : 'Chưa có tài khoản? Đăng ký',
                    ),
                  ),
                ],
                TextButton(
                  onPressed: _busy ? null : () => context.go('/games'),
                  child: const Text('Chơi mini-game không cần đăng nhập'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
