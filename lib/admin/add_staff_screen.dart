import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/api_client.dart';
import '../core/theme.dart';

class AddStaffScreen extends StatefulWidget {
  const AddStaffScreen({super.key});

  @override
  State<AddStaffScreen> createState() => _AddStaffScreenState();
}

class _AddStaffScreenState extends State<AddStaffScreen> {
  final _name = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _nameFocus = FocusNode();
  final _userFocus = FocusNode();
  final _passFocus = FocusNode();

  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pass.addListener(_onPassChanged);
    _name.addListener(_refresh);
    _user.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  void _onPassChanged() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    _pass.dispose();
    _nameFocus.dispose();
    _userFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (_name.text.trim().isEmpty ||
        _user.text.trim().isEmpty ||
        _pass.text.length < 6) {
      setState(() => _error =
          'Enter name, username and a password of 6+ characters');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiClient.I.addStaff(
          _name.text.trim(), _user.text.trim(), _pass.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _canSubmit =>
      _name.text.trim().isNotEmpty &&
      _user.text.trim().isNotEmpty &&
      _pass.text.length >= 6 &&
      !_busy;

  double get _strength {
    final v = _pass.text;
    if (v.isEmpty) return 0;
    var score = 0.0;
    if (v.length >= 6) score += 0.33;
    if (v.length >= 10) score += 0.17;
    if (RegExp(r'[A-Z]').hasMatch(v)) score += 0.17;
    if (RegExp(r'[0-9]').hasMatch(v)) score += 0.17;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(v)) score += 0.16;
    return score.clamp(0, 1);
  }

  Color _strengthColor() {
    final s = _strength;
    if (s < 0.4) return Colors.redAccent;
    if (s < 0.7) return Colors.orangeAccent;
    return AppColors.live;
  }

  String _strengthLabel() {
    final s = _strength;
    if (_pass.text.isEmpty) return '';
    if (s < 0.4) return 'Weak';
    if (s < 0.7) return 'Fair';
    if (s < 0.95) return 'Strong';
    return 'Excellent';
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      backgroundColor: AppColors.bg,
      resizeToAvoidBottomInset: true,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ------------------------------------------------------------
          //  Hero header
          // ------------------------------------------------------------
          SliverAppBar(
            pinned: true,
            expandedHeight: 200,
            elevation: 0,
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            backgroundColor: AppColors.bg,
            iconTheme: const IconThemeData(color: Colors.white),
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Container(
                decoration: BoxDecoration(
                  gradient: AppColors.headerGradient,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(32),
                  ),
                ),
                child: Stack(
                  children: [
                    // Decorative glows
                    Positioned(
                      top: -80,
                      right: -60,
                      child: Container(
                        width: 240,
                        height: 240,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              Colors.white.withOpacity(0.16),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -100,
                      left: -40,
                      child: Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppColors.accent2.withOpacity(0.28),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Faint grid dots for depth
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _DotGridPainter(
                            color: Colors.white.withOpacity(0.06),
                          ),
                        ),
                      ),
                    ),
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding:
                            const EdgeInsets.fromLTRB(24, 12, 24, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 44),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.22),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  Icon(Icons.verified_user_rounded,
                                      size: 12, color: Colors.white),
                                  SizedBox(width: 6),
                                  Text(
                                    'NEW LOGIN',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Add a team\nmember',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                                letterSpacing: -0.8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Create a secure login for a new staff account.',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.8),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ------------------------------------------------------------
          //  Form fields
          // ------------------------------------------------------------
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              20,
              24,
              20,
              bottomInset > 0 ? bottomInset + 100 : 140,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _SectionLabel(label: 'Personal details', delay: 60),
                const SizedBox(height: 12),
                _FieldCard(
                  delay: 100,
                  icon: Icons.badge_outlined,
                  iconColor: AppColors.accent,
                  label: 'Full name',
                  hint: 'e.g. Ravi Kumar',
                  controller: _name,
                  focus: _nameFocus,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _userFocus.requestFocus(),
                  isValid: _name.text.trim().isNotEmpty,
                ),
                const SizedBox(height: 12),
                _FieldCard(
                  delay: 160,
                  icon: Icons.person_outline_rounded,
                  iconColor: AppColors.accent2,
                  label: 'Username',
                  hint: 'for signing in',
                  controller: _user,
                  focus: _userFocus,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _passFocus.requestFocus(),
                  isValid: _user.text.trim().isNotEmpty,
                  prefix: '@',
                ),
                const SizedBox(height: 24),
                _SectionLabel(label: 'Security', delay: 220),
                const SizedBox(height: 12),
                _FieldCard(
                  delay: 260,
                  icon: Icons.lock_outline_rounded,
                  iconColor: AppColors.live,
                  label: 'Password',
                  hint: 'Minimum 6 characters',
                  controller: _pass,
                  focus: _passFocus,
                  obscureText: _hide,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  isValid: _pass.text.length >= 6,
                  suffix: IconButton(
                    splashRadius: 22,
                    icon: Icon(
                      _hide
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: Colors.white.withOpacity(0.55),
                    ),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),

                // Password strength meter
                if (_pass.text.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _StrengthMeter(
                    strength: _strength,
                    color: _strengthColor(),
                    label: _strengthLabel(),
                  ),
                ],

                // Error banner
                if (_error != null) ...[
                  const SizedBox(height: 18),
                  _ErrorBanner(message: _error!),
                ],

                const SizedBox(height: 32),

                // Submit button
                _SubmitButton(
                  enabled: _canSubmit,
                  busy: _busy,
                  onPressed: _save,
                ),

                const SizedBox(height: 16),
                Center(
                  child: Text(
                    'The new member can sign in immediately after creation.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.4),
                      fontSize: 11.5,
                      height: 1.5,
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Field card                                                         */
/* ------------------------------------------------------------------ */

class _FieldCard extends StatelessWidget {
  const _FieldCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.hint,
    required this.controller,
    required this.focus,
    required this.isValid,
    this.obscureText = false,
    this.autocorrect = true,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.suffix,
    this.prefix,
    this.delay = 0,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String hint;
  final TextEditingController controller;
  final FocusNode focus;
  final bool isValid;
  final bool obscureText;
  final bool autocorrect;
  final TextCapitalization textCapitalization;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;
  final String? prefix;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: focus.hasFocus
              ? iconColor.withOpacity(0.6)
              : Colors.white.withOpacity(0.08),
          width: focus.hasFocus ? 1.4 : 1,
        ),
        boxShadow: [
          if (focus.hasFocus)
            BoxShadow(
              color: iconColor.withOpacity(0.18),
              blurRadius: 18,
              spreadRadius: -4,
              offset: const Offset(0, 6),
            ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Icon tile
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(focus.hasFocus ? 0.22 : 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: Colors.white.withOpacity(0.5),
                        ),
                      ),
                      if (isValid) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.check_circle_rounded,
                            size: 12, color: AppColors.live),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (prefix != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: Text(
                            prefix!,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.4),
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      Expanded(
                        child: TextField(
                          controller: controller,
                          focusNode: focus,
                          obscureText: obscureText,
                          autocorrect: autocorrect,
                          textCapitalization: textCapitalization,
                          textInputAction: textInputAction,
                          onSubmitted: onSubmitted,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            letterSpacing: 0.1,
                          ),
                          cursorColor: iconColor,
                          decoration: InputDecoration(
                            isDense: true,
                            filled: false,
                            fillColor: Colors.transparent,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 4),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            hintText: hint,
                            hintStyle: TextStyle(
                              color: Colors.white.withOpacity(0.32),
                              fontWeight: FontWeight.w400,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (suffix != null) suffix!,
          ],
        ),
      ),
    )
        .animate()
        .fadeIn(delay: delay.ms, duration: 320.ms)
        .slideY(begin: 0.1, curve: Curves.easeOutCubic);
  }
}

/* ------------------------------------------------------------------ */
/*  Section label                                                      */
/* ------------------------------------------------------------------ */

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, this.delay = 0});
  final String label;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: AppColors.accent2,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: Colors.white.withOpacity(0.55),
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
          ),
        ),
      ],
    ).animate().fadeIn(delay: delay.ms, duration: 320.ms);
  }
}

/* ------------------------------------------------------------------ */
/*  Password strength meter                                            */
/* ------------------------------------------------------------------ */

class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({
    required this.strength,
    required this.color,
    required this.label,
  });

  final double strength;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: strength),
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  builder: (_, value, __) => Stack(
                    children: [
                      Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: value,
                        child: Container(
                          height: 5,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                color.withOpacity(0.7),
                                color,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: color.withOpacity(0.5),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ],
    ).animate().fadeIn(duration: 220.ms);
  }
}

/* ------------------------------------------------------------------ */
/*  Error banner                                                       */
/* ------------------------------------------------------------------ */

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.locationOff.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.locationOff.withOpacity(0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded,
              color: AppColors.locationOff, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.locationOff,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 260.ms).shakeX(amount: 3);
  }
}

/* ------------------------------------------------------------------ */
/*  Submit button                                                      */
/* ------------------------------------------------------------------ */

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({
    required this.enabled,
    required this.busy,
    required this.onPressed,
  });

  final bool enabled;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: enabled
            ? const LinearGradient(
                colors: [AppColors.accent, Color(0xFF2563EB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: enabled ? null : Colors.white.withOpacity(0.06),
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: AppColors.accent.withOpacity(0.45),
                  blurRadius: 22,
                  spreadRadius: -4,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? onPressed : null,
          child: Center(
            child: busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.person_add_alt_1_rounded,
                          size: 18, color: Colors.white),
                      const SizedBox(width: 10),
                      Text(
                        'Create staff',
                        style: TextStyle(
                          color: enabled
                              ? Colors.white
                              : Colors.white.withOpacity(0.4),
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    )
        .animate()
        .fadeIn(delay: 340.ms, duration: 320.ms)
        .slideY(begin: 0.08, curve: Curves.easeOutCubic);
  }
}

/* ------------------------------------------------------------------ */
/*  Decorative dot grid                                                */
/* ------------------------------------------------------------------ */

class _DotGridPainter extends CustomPainter {
  _DotGridPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const spacing = 22.0;
    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter old) =>
      old.color != color;
}