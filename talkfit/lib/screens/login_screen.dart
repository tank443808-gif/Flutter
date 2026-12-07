import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';

/// 로그인 / 회원가입 화면. 성공 시 true 를 반환하며 pop 한다.
/// (현재는 실제 인증 없이 상태만 변경)
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _signUp = false;
  bool _agree = false;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  Future<void> _login(String provider, {String? email}) async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 700)); // 인증 요청 시뮬레이션
    if (!mounted) return;
    AppScope.read(context).login(provider: provider, email: email);
    Navigator.pop(context, true);
  }

  void _submitEmail() {
    if (!_formKey.currentState!.validate()) return;
    if (_signUp && !_agree) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('필수 약관에 동의해 주세요.')));
      return;
    }
    _login('이메일', email: _email.text.trim());
  }

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 14),
    child: Text(s, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TalkColors.background,
        shape: const Border(),
        leading: IconButton(
          tooltip: '닫기',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: AbsorbPointer(
              absorbing: _loading,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: HomeLogoButton(logo: TalkLogo(size: 44, showSlogan: true))),
                  const SizedBox(height: 28),
                  BrandCard(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(_signUp ? '회원가입' : '로그인', style: t.headlineSmall),
                        const SizedBox(height: 4),
                        Text('연습 기록을 저장하고 성장 과정을 확인해 보세요.', style: t.bodySmall),
                        const SizedBox(height: 24),
                        _SocialButton(
                          label: 'Google로 계속하기',
                          leading: const Text(
                            'G',
                            style: TextStyle(color: TalkColors.primary, fontWeight: FontWeight.w900, fontSize: 18),
                          ),
                          bg: Colors.white,
                          onPressed: () => _login('Google'),
                        ),
                        const SizedBox(height: 10),
                        _SocialButton(
                          label: '카카오로 계속하기',
                          leading: const Icon(Icons.chat_bubble_rounded, size: 18, color: Color(0xFF3C1E1E)),
                          bg: const Color(0xFFFEE500),
                          onPressed: () => _login('카카오'),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Row(
                            children: [
                              Expanded(child: Divider()),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Text('또는 이메일', style: TextStyle(color: TalkColors.textSecondary, fontSize: 12)),
                              ),
                              Expanded(child: Divider()),
                            ],
                          ),
                        ),
                        Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('이메일'),
                              TextFormField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(
                                  hintText: 'name@example.com',
                                  prefixIcon: Icon(Icons.mail_outline_rounded),
                                ),
                                validator: (v) => v != null && RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())
                                    ? null
                                    : '올바른 이메일을 입력해 주세요.',
                              ),
                              _label('비밀번호'),
                              TextFormField(
                                controller: _pw,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  hintText: '8자 이상',
                                  prefixIcon: Icon(Icons.lock_outline_rounded),
                                ),
                                validator: (v) => (v ?? '').length >= 8 ? null : '8자 이상 입력해 주세요.',
                              ),
                              if (_signUp) ...[
                                _label('비밀번호 확인'),
                                TextFormField(
                                  controller: _pw2,
                                  obscureText: true,
                                  decoration: const InputDecoration(
                                    hintText: '비밀번호를 한 번 더 입력',
                                    prefixIcon: Icon(Icons.lock_outline_rounded),
                                  ),
                                  validator: (v) => v == _pw.text ? null : '비밀번호가 일치하지 않습니다.',
                                ),
                                const SizedBox(height: 8),
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity: ListTileControlAffinity.leading,
                                  value: _agree,
                                  onChanged: (v) => setState(() => _agree = v ?? false),
                                  title: const Text('(필수) 서비스 이용약관 및 개인정보 처리방침 동의', style: TextStyle(fontSize: 13.5)),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: TalkColors.primarySoft,
                                    borderRadius: BorderRadius.circular(TalkRadius.button),
                                  ),
                                  child: const Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.info_outline_rounded, size: 18, color: TalkColors.primary),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '이미 Google·카카오로 가입한 이메일이라면 해당 방식으로 로그인해 주세요.',
                                          style: TextStyle(fontSize: 12.5, color: TalkColors.text, height: 1.45),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        FilledButton(
                          onPressed: _submitEmail,
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                          child: _loading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : Text(_signUp ? '가입하기' : '로그인'),
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () => setState(() {
                            _signUp = !_signUp;
                            _formKey.currentState?.reset();
                          }),
                          child: Text(_signUp ? '이미 계정이 있어요 · 로그인' : '계정이 없나요? 회원가입'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    style: TextButton.styleFrom(foregroundColor: TalkColors.textSecondary),
                    child: const Text('비회원으로 계속하기'),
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

class _SocialButton extends StatelessWidget {
  const _SocialButton({required this.label, required this.leading, required this.bg, required this.onPressed});
  final String label;
  final Widget leading;
  final Color bg;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: TalkColors.text,
        minimumSize: const Size.fromHeight(52),
        side: BorderSide(color: bg == Colors.white ? TalkColors.border : bg),
      ),
      child: Row(
        children: [
          SizedBox(width: 24, child: Center(child: leading)),
          Expanded(child: Text(label, textAlign: TextAlign.center)),
          const SizedBox(width: 24),
        ],
      ),
    );
  }
}
