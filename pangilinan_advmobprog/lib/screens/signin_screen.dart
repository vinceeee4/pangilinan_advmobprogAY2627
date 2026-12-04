import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../constants.dart';
import '../models/user.dart';
import '../services/user_service.dart';
import '../widgets/custom_text.dart';

// Lab 4 - ENHANCEMENT 2: custom sign-in screen.
// Lab 5 - ENHANCEMENT 2: the user picks the backend
//   * DummyJSON -> username + password -> POST /auth/login
//   * Firebase  -> email + password    -> FirebaseAuth.signInWithEmailAndPassword
// Both save the same session keys, so the rest of the app is unchanged.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscure = true;
  String _loginType = LoginType.firebase;

  bool get _isFirebase => _loginType == LoginType.firebase;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _login() async {
    final service = userService.value;
    // Validate first so the spinner never gets stuck on invalid input.
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
    });
    try {
      final Map<String, dynamic> response;
      if (_isFirebase) {
        response = await service.firebaseLogin(
          email: _usernameController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        // loginUser() already saves the user to SharedPreferences
        response = await service.loginUser(
          _usernameController.text.trim(),
          _passwordController.text,
        );
      }

      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });

      Navigator.pushReplacementNamed(context, '/home', arguments: response);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Login failed: ${authErrorMessage(e)}')),
      );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset('assets/images/app_logo.png', height: 84.h),
                  SizedBox(height: 16.h),
                  CustomText(
                    text: 'Welcome back',
                    fontSize: 26.sp,
                    fontWeight: FontWeight.w700,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 4.h),
                  CustomText(
                    text: 'Sign in to continue shopping',
                    fontSize: 13.sp,
                    color: Colors.grey,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 24.h),
                  // Lab 5: choose the authentication backend
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: LoginType.firebase,
                        label: Text('Firebase'),
                        icon: Icon(Icons.local_fire_department_outlined),
                      ),
                      ButtonSegment(
                        value: LoginType.dummyJson,
                        label: Text('DummyJSON'),
                        icon: Icon(Icons.cloud_outlined),
                      ),
                    ],
                    selected: {_loginType},
                    onSelectionChanged: (s) => setState(() {
                      _loginType = s.first;
                      _formKey.currentState?.reset();
                    }),
                  ),
                  SizedBox(height: 20.h),
                  TextFormField(
                    controller: _usernameController,
                    textInputAction: TextInputAction.next,
                    keyboardType: _isFirebase
                        ? TextInputType.emailAddress
                        : TextInputType.text,
                    decoration: _isFirebase
                        ? _decoration('Email', Icons.mail_outline)
                        : _decoration('Username', Icons.person_outline),
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (value.isEmpty) {
                        return _isFirebase
                            ? 'Please enter your email'
                            : 'Please enter your username';
                      }
                      if (_isFirebase && !isValidEmail(value)) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 16.h),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) {
                      if (!_isLoading) _login();
                    },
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
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Please enter your password'
                        : null,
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
                      onPressed: _isLoading ? null : _login,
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
                              text: 'Log In',
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  if (_isFirebase)
                    // Lab 5 - ENHANCEMENT 2: go to the sign-up screen
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CustomText(
                          text: "Don't have an account?",
                          fontSize: 13.sp,
                        ),
                        TextButton(
                          onPressed: () =>
                              Navigator.pushNamed(context, '/signup'),
                          child: CustomText(
                            text: 'Sign up',
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                            color: kPrimary,
                          ),
                        ),
                      ],
                    )
                  else
                    // Demo account hint (from https://dummyjson.com/users)
                    Container(
                      padding: EdgeInsets.all(12.r),
                      decoration: BoxDecoration(
                        color: kAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: CustomText(
                        text: 'Demo account: emilys / emilyspass',
                        fontSize: 12.sp,
                        textAlign: TextAlign.center,
                      ),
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

/// Simple email format check shared by the auth screens.
bool isValidEmail(String value) =>
    RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$').hasMatch(value);
