import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../constants.dart';
import '../models/user.dart';
import '../services/user_service.dart';
import '../widgets/custom_text.dart';

// Lab 4 - ENHANCEMENT 3: Profile screen rendering the saved User model.
// Lab 5 - ENHANCEMENT 3:
//   * data comes from UserService().getUserData() (via getUser())
//   * details shown depend on the LoginType (DummyJSON vs Firebase)
//   * update username, change password, delete account, logout
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final UserService _userService = userService.value;
  late Future<User> _userFuture = _userService.getUser();

  void _reload() => setState(() => _userFuture = _userService.getUser());

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _logout() async {
    await _userService.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/signin', (_) => false);
  }

  // ---------------------------------------------------------------- username
  Future<void> _editUsername(User user) async {
    final controller = TextEditingController(text: user.username);
    final formKey = GlobalKey<FormState>();
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update username'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'New username'),
            validator: (v) {
              final u = v?.trim() ?? '';
              if (!RegExp(r'^[a-zA-Z0-9_.]{3,20}$').hasMatch(u)) {
                return '3–20 letters, numbers, _ or .';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, controller.text.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (newName == null || newName == user.username) return;
    try {
      await _userService.changeUsername(newName);
      _toast('Username updated to @$newName');
      _reload();
    } catch (e) {
      _toast('Update failed: ${authErrorMessage(e)}');
    }
  }

  // ---------------------------------------------------------------- password
  Future<void> _changePassword(User user) async {
    final current = TextEditingController();
    final next = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change password'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: current,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                ),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              ),
              TextFormField(
                controller: next,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password'),
                validator: (v) {
                  final p = v ?? '';
                  if (p.length < 8) return 'At least 8 characters';
                  if (!p.contains(RegExp(r'[A-Z]')) ||
                      !p.contains(RegExp(r'[a-z]')) ||
                      !p.contains(RegExp(r'[0-9]'))) {
                    return 'Use upper, lower case and a number';
                  }
                  if (p == current.text) return 'Must differ from current';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Change'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _userService.changePassword(
        currentPassword: current.text,
        newPassword: next.text,
      );
      _toast(
        user.isFirebase
            ? 'Password changed'
            : 'Password change sent to DummyJSON (simulated)',
      );
    } catch (e) {
      _toast('Change failed: ${authErrorMessage(e)}');
    }
  }

  // ---------------------------------------------------------- delete account
  Future<void> _deleteAccount(User user) async {
    final password = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
        title: const Text('Delete account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              user.isFirebase
                  ? 'This permanently deletes your Firebase account. Enter your password to confirm.'
                  : 'DummyJSON only simulates deletion. You will be logged out.',
            ),
            if (user.isFirebase)
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _userService.removeAccount(password: password.text);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/signin', (_) => false);
      messenger.showSnackBar(const SnackBar(content: Text('Account deleted')));
    } catch (e) {
      _toast('Delete failed: ${authErrorMessage(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<User>(
      future: _userFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: CustomText(text: 'Could not load profile', fontSize: 14.sp),
          );
        }
        final user = snapshot.data!;

        // Details depend on the login type
        final details = <_InfoTile>[
          _InfoTile(
            icon: Icons.mail_outline,
            label: 'Email',
            value: user.email,
          ),
          if (user.isFirebase) ...[
            _InfoTile(
              icon: Icons.cake_outlined,
              label: 'Age',
              value: user.age > 0 ? '${user.age}' : '',
            ),
            _InfoTile(
              icon: Icons.phone_outlined,
              label: 'Contact no.',
              value: user.contactNo,
            ),
            _InfoTile(
              icon: Icons.fingerprint,
              label: 'Firebase UID',
              value: user.uid,
            ),
          ] else ...[
            _InfoTile(icon: Icons.wc, label: 'Gender', value: user.gender),
            _InfoTile(
              icon: Icons.badge_outlined,
              label: 'User ID',
              value: '#${user.id}',
            ),
          ],
        ];

        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: EdgeInsets.all(16.r),
            children: [
              // Header card: avatar + name + @username + login type
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 24.h),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 46.r,
                        backgroundColor: kAccent.withValues(alpha: 0.2),
                        foregroundImage: user.image.isNotEmpty
                            ? NetworkImage(user.image)
                            : null,
                        child: CustomText(
                          text: user.fullName.isNotEmpty
                              ? user.fullName[0].toUpperCase()
                              : '?',
                          fontSize: 30.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      CustomText(
                        text: user.fullName,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w600,
                      ),
                      CustomText(
                        text: '@${user.username}',
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: kAccent,
                      ),
                      SizedBox(height: 8.h),
                      Chip(
                        avatar: Icon(
                          user.isFirebase
                              ? Icons.local_fire_department
                              : Icons.cloud,
                          size: 16.sp,
                        ),
                        label: Text(
                          user.isFirebase
                              ? 'Firebase account'
                              : 'DummyJSON account',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < details.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                      details[i],
                    ],
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              // Account actions
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: const Text('Update username'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _editUsername(user),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.password),
                      title: const Text('Change password'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _changePassword(user),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_forever_outlined,
                        color: Colors.redAccent,
                      ),
                      title: const Text(
                        'Delete account',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                      onTap: () => _deleteAccount(user),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20.h),
              SizedBox(
                height: 52.h,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6150),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                  ),
                  onPressed: _logout,
                  icon: const Icon(Icons.logout),
                  label: CustomText(
                    text: 'Log Out',
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: kAccent),
      title: CustomText(
        text: label,
        fontSize: 14.sp,
        fontWeight: FontWeight.w600,
      ),
      trailing: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 190.w),
        child: CustomText(
          text: value.isEmpty ? '-' : value,
          fontSize: 13.sp,
          color: Colors.grey,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.right,
        ),
      ),
    );
  }
}
