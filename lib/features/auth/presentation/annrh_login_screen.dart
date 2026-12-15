import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/models/local_session.dart';
import '../../local/presentation/local_scaffold.dart';
import '../../../core/providers/firebase_providers.dart';

class AnnrhLoginScreen extends ConsumerStatefulWidget {
  const AnnrhLoginScreen({super.key});
  @override
  ConsumerState<AnnrhLoginScreen> createState() => _AnnrhLoginScreenState();
}

class _AnnrhLoginScreenState extends ConsumerState<AnnrhLoginScreen> {
  final _email = TextEditingController(),
      _password = TextEditingController(),
      _name = TextEditingController();
  bool _register = false, _busy = false, _obscure = true;
  DateTime? _birthday;
  String? _gender;
  String? _error;
  int _request = 0;

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: 'Chọn ngày, tháng, năm sinh',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
      fieldLabelText: 'Ngày sinh',
      fieldHintText: 'Ngày / tháng / năm',
    );
    if (date != null && mounted) setState(() => _birthday = date);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    FocusManager.instance.primaryFocus?.unfocus();
    final registering = _register;
    final email = _email.text.trim();
    final password = _password.text;
    final name = _name.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email) ||
        password.isEmpty ||
        (registering && (name.isEmpty || password.length < 8))) {
      setState(() {
        _error = registering
            ? 'Nhập tên, email hợp lệ và mật khẩu ít nhất 8 ký tự.'
            : 'mật khẩu hoặc tài khoản không đúng.';
      });
      return;
    }
    if (registering && (_birthday == null || _gender == null)) {
      setState(() => _error = 'Hãy chọn ngày, tháng, năm sinh và giới tính.');
      return;
    }
    final request = ++_request;
    setState(() {
      _busy = true;
      _error = null;
    });
    final timeout = Timer(const Duration(seconds: 30), () {
      if (!mounted || request != _request) return;
      setState(() {
        _busy = false;
        _error = 'Máy chủ phản hồi quá lâu. Kiểm tra mạng rồi thử đăng nhập hoặc thử lại.';
      });
    });
    try {
      final controller = ref.read(localSessionProvider.notifier);
      await (registering
          ? controller.register(
              name,
              email,
              password,
              birthday:
                  '${_birthday!.year}-${_birthday!.month.toString().padLeft(2, '0')}-${_birthday!.day.toString().padLeft(2, '0')}',
              gender: _gender!,
            )
          : controller.login(email, password));
      if (mounted && request == _request) setState(() => _error = null);
    } catch (error) {
      if (mounted && request == _request) {
        setState(() => _error = backendError(error));
      }
    } finally {
      timeout.cancel();
      if (mounted && request == _request) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE1EBFC), Color(0xFFF8D5E9), Color(0xFFFFEFCF)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.favorite_rounded,
                    color: Color(0xFFBB7729),
                    size: 56,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'duolet',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 54,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -3,
                    ),
                  ),
                  const Text(
                    'Giữ lại những ngày có nhau.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),
                  Text(
                    _register ? 'Tạo tài khoản' : 'Chào bạn trở lại',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 20),
                  if (_register) ...[
                    TextField(
                      controller: _name,
                      enabled: !_busy,
                      decoration: const InputDecoration(
                        labelText: 'Tên của bạn',
                      ),
                      maxLength: 50,
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('registration-birthday'),
                      onPressed: _busy ? null : _pickBirthday,
                      icon: const Icon(Icons.cake_outlined),
                      label: Text(
                        _birthday == null
                            ? 'Ngày / tháng / năm sinh'
                            : '${_birthday!.day.toString().padLeft(2, '0')}/${_birthday!.month.toString().padLeft(2, '0')}/${_birthday!.year}',
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.all(16),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: const ValueKey('registration-gender'),
                      initialValue: _gender,
                      decoration: const InputDecoration(labelText: 'Giới tính'),
                      items: profileGenders.entries
                          .map(
                            (g) => DropdownMenuItem(
                              value: g.key,
                              child: Text(g.value),
                            ),
                          )
                          .toList(),
                      onChanged: _busy
                          ? null
                          : (value) => setState(() => _gender = value),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _email,
                    enabled: !_busy,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _password,
                    enabled: !_busy,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu',
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 24),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      semanticsLabel: _error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.all(18),
                      backgroundColor: const Color(0xFF242020),
                    ),
                    child: Text(
                      _busy
                          ? 'Đang xử lý…'
                          : _register
                          ? 'Tạo tài khoản'
                          : 'Đăng nhập',
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _register = !_register;
                            _request++;
                            _error = null;
                          }),
                    child: Text(
                      _register
                          ? 'Đã có tài khoản? Đăng nhập'
                          : 'Chưa có tài khoản? Đăng ký',
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (ref.watch(demoModeProvider))
                    const Text(
                      'BẢN LOCAL\nTài khoản thử: an@annrh.local, binh@annrh.local, chi@annrh.local\nMật khẩu mẫu: Annrh123!\nTài khoản tự đăng ký chỉ có trên máy này.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: Color(0xFF665A62),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
