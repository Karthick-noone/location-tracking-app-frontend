import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../core/api_client.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../staff/permission_flow.dart';
import 'auth_provider.dart';

/// Premium, centered login: soft gradient backdrop with glow blobs, a
/// frosted glass card vertically centered on screen, and a visible
/// server-address control (top-right icon).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_user.text.trim().isEmpty || _pass.text.isEmpty) return;
    FocusScope.of(context).unfocus();
    await context.read<AuthProvider>().login(
      _user.text,
      _pass.text,
      beforeCommit: (user) async {
        if (user.isAdmin) return true;
        final granted = await ensureTrackingPermissions(context);
        if (!granted && mounted) await SystemNavigator.pop();
        return granted;
      },
    );
  }

  Future<void> _serverDialog() async {
    final ctrl = TextEditingController(text: await Storage.apiUrl);
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Server address'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.url,
          decoration:
              const InputDecoration(hintText: 'https://api.yourdomain.com'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (saved == true) {
      await Storage.setApiUrl(ctrl.text);
      await ApiClient.I.loadBaseUrl();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Server address saved')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          // Backdrop: deep gradient + soft glow blobs for a premium feel.
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF14123A), AppColors.bg, Color(0xFF0A0A16)],
                ),
              ),
            ),
          ),
          Positioned(
            top: -90,
            right: -60,
            child: _glow(AppColors.accent, 240),
          ),
          Positioned(
            bottom: -100,
            left: -80,
            child: _glow(AppColors.accent2, 260),
          ),
          // SafeArea(
          //   child: Row(
          //     children: [
          //       Expanded(
          //         child: Align(
          //           alignment: Alignment.topRight,
          //           child: Padding(
          //             padding: const EdgeInsets.only(top: 4, right: 8),
          //             child: IconButton(
          //               onPressed: _serverDialog,
          //               tooltip: 'Server address',
          //               icon: Icon(Icons.settings_ethernet_rounded,
          //                   color: Colors.white.withOpacity(0.55)),
          //             ),
          //           ),
          //         ),
          //       ),
          //     ],
          //   ),
          // ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.headerGradient,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accent.withOpacity(0.45),
                            blurRadius: 28,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.radar_rounded,
                          size: 38, color: Colors.white),
                    )
                        .animate()
                        .scale(duration: 450.ms, curve: Curves.easeOutBack),
                    const SizedBox(height: 18),
                    const Text(
                      'Welcome back',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
                    ).animate().fadeIn(delay: 100.ms),
                    const SizedBox(height: 4),
                    // Text(
                    //   'Sign in to continue tracking',
                    //   style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13.5),
                    // ).animate().fadeIn(delay: 160.ms),
                    const SizedBox(height: 28),
                    _GlassPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _user,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              hintText: 'Username',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _pass,
                            obscureText: _hide,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              hintText: 'Password',
                              prefixIcon:
                                  const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                icon: Icon(_hide
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined),
                                onPressed: () => setState(() => _hide = !_hide),
                              ),
                            ),
                          ),
                          if (auth.error != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 11),
                              decoration: BoxDecoration(
                                color: AppColors.locationOff.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color:
                                        AppColors.locationOff.withOpacity(0.3)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline,
                                      size: 18, color: AppColors.locationOff),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(auth.error!,
                                        style: const TextStyle(
                                            color: AppColors.locationOff,
                                            fontSize: 13)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          FilledButton(
                            onPressed: auth.busy ? null : _submit,
                            child: auth.busy
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.4, color: Colors.white),
                                  )
                                : const Text('Sign in'),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 220.ms).slideY(begin: 0.08),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glow(Color color, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
              colors: [color.withOpacity(0.28), color.withOpacity(0)]),
        ),
      );
}

/// Frosted glass card used for the sign-in form — rounded, soft border,
/// subtle blur over the glowing backdrop.
class _GlassPanel extends StatelessWidget {
  final Widget child;
  const _GlassPanel({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.card.withOpacity(0.55),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
