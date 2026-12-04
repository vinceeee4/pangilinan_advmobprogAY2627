import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../constants.dart';
import '../services/user_service.dart';
import '../widgets/custom_text.dart';
import 'signin_screen.dart' show isValidEmail;

// Lab 5 - ENHANCEMENT 2: Sign-up screen (Firebase).
// Fields follow https://dummyjson.com/users:
//   firstName, lastName, age, contactNo (phone), username, email, password.
// Creates the account with FirebaseAuth, sets the displayName to the
// username and saves the other details through UserService.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fName = TextEditingController();
  final _lName = TextEditingController();
  final _age = TextEditingController();
  final _contactNo = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _isLoading = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    // Rebuild the password checklist while typing
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [
      _fName,
      _lName,
      _age,
      _contactNo,
      _username,
      _email,
      _password,
      _confirm,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---- password rules (shown live under the field) ----
  static final _rules = <String, bool Function(String)>{
    'At least 8 characters': (p) => p.length >= 8,
    'An uppercase letter': (p) => p.contains(RegExp(r'[A-Z]')),
    'A lowercase letter': (p) => p.contains(RegExp(r'[a-z]')),
    'A number': (p) => p.contains(RegExp(r'[0-9]')),
    'A special character': (p) => p.contains(RegExp(r'[^A-Za-z0-9]')),
  };

  String? _validatePassword(String? v) {
    final p = v ?? '';
    for (final rule in _rules.entries) {
      if (!rule.value(p)) return 'Password needs: ${rule.key.toLowerCase()}';
    }
    return null;
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final session = await userService.value.firebaseSignUp(
        firstName: _fName.text.trim(),
        lastName: _lName.text.trim(),
        age: int.parse(_age.text.trim()),
        contactNo: _contactNo.text.trim(),
        username: _username.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account created! Welcome 🎉')),
      );
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/home',
        (_) => false,
        arguments: session,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sign up failed: ${authErrorMessage(e)}')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  InputDecoration _decoration(String label, IconData icon, {Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      suffixIcon: suffix,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
    );
  }

  String? _required(String? v, String field) =>
      (v == null || v.trim().isEmpty) ? '$field is required' : null;

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: 14.h);
    return Scaffold(
      appBar: AppBar(
        title: CustomText(
          text: 'Create account',
          fontSize: 20.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(20.r),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CustomText(
                  text: 'Personal details',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
                SizedBox(height: 10.h),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _fName,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: _decoration(
                          'First name',
                          Icons.badge_outlined,
                        ),
                        validator: (v) => _required(v, 'First name'),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: TextFormField(
                        controller: _lName,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: _decoration(
                          'Last name',
                          Icons.badge_outlined,
                        ),
                        validator: (v) => _required(v, 'Last name'),
                      ),
                    ),
                  ],
                ),
                gap,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110.w,
                      child: TextFormField(
                        controller: _age,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        textInputAction: TextInputAction.next,
                        decoration: _decoration('Age', Icons.cake_outlined),
                        validator: (v) {
                          final age = int.tryParse(v ?? '');
                          if (age == null) return 'Required';
                          if (age < 13 || age > 120) return '13–120';
                          return null;
                        },
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: TextFormField(
                        controller: _contactNo,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        decoration: _decoration(
                          'Contact no.',
                          Icons.phone_outlined,
                        ),
                        validator: (v) {
                          final digits = (v ?? '').replaceAll(
                            RegExp(r'\D'),
                            '',
                          );
                          if (digits.isEmpty) return 'Contact no. is required';
                          if (digits.length < 10 || digits.length > 13) {
                            return 'Enter a valid number';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 22.h),
                CustomText(
                  text: 'Account',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
                SizedBox(height: 10.h),
                TextFormField(
                  controller: _username,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration('Username', Icons.alternate_email),
                  validator: (v) {
                    final u = v?.trim() ?? '';
                    if (u.isEmpty) return 'Username is required';
                    if (!RegExp(r'^[a-zA-Z0-9_.]{3,20}$').hasMatch(u)) {
                      return '3–20 letters, numbers, _ or .';
                    }
                    return null;
                  },
                ),
                gap,
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration('Email address', Icons.mail_outline),
                  validator: (v) {
                    final e = v?.trim() ?? '';
                    if (e.isEmpty) return 'Email is required';
                    if (!isValidEmail(e)) return 'Enter a valid email address';
                    return null;
                  },
                ),
                gap,
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(
                    'Password',
                    Icons.lock_outline,
                    suffix: IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: _validatePassword,
                ),
                SizedBox(height: 8.h),
                // Live password checklist
                ..._rules.entries.map((rule) {
                  final ok = rule.value(_password.text);
                  return Padding(
                    padding: EdgeInsets.only(left: 4.w, bottom: 2.h),
                    child: Row(
                      children: [
                        Icon(
                          ok
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 16.sp,
                          color: ok ? Colors.green : Colors.grey,
                        ),
                        SizedBox(width: 6.w),
                        CustomText(
                          text: rule.key,
                          fontSize: 12.sp,
                          color: ok ? Colors.green : Colors.grey,
                        ),
                      ],
                    ),
                  );
                }),
                gap,
                TextFormField(
                  controller: _confirm,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) {
                    if (!_isLoading) _signUp();
                  },
                  decoration: _decoration('Confirm password', Icons.lock_reset),
                  validator: (v) =>
                      v != _password.text ? 'Passwords do not match' : null,
                ),
                SizedBox(height: 24.h),
                SizedBox(
                  height: 52.h,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: kPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    onPressed: _isLoading ? null : _signUp,
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : CustomText(
                            text: 'Sign Up',
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                  ),
                ),
                SizedBox(height: 8.h),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: CustomText(
                    text: 'Already have an account? Log in',
                    fontSize: 13.sp,
                    color: kPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
