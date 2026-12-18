import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../auth/auth_provider.dart';
import '../core/theme.dart';
import 'permission_flow.dart';
import 'staff_controller.dart';
import 'tracking_service.dart';

/// Staff screen for the always-on variant: no clock in/out. Location sharing
/// starts automatically once permissions are granted and runs for as long as
/// the user stays logged in; logging out is the only control shown.
class TrackingGateScreen extends StatefulWidget {
  const TrackingGateScreen({super.key});

  @override
  State<TrackingGateScreen> createState() => _TrackingGateScreenState();
}

enum _Stage { checking, needsPermission, starting, active, blocked, error }

enum _RpsPhase { picking, result }

class _TrackingGateScreenState extends State<TrackingGateScreen>
    with WidgetsBindingObserver {
  _Stage _stage = _Stage.checking;
  String? _message;

  // ---- Rock Paper Scissors state ----
  static const _rpsChoices = ['Rock', 'Paper', 'Scissors'];
  _RpsPhase _rpsPhase = _RpsPhase.picking;
  String? _computerChoice;
  String? _userChoice;
  String? _result; // 'win' | 'lose' | 'draw'

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _rollComputerChoice(); // computer secretly picks first
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from Settings after granting a permission: try again.
    if (state == AppLifecycleState.resumed &&
        (_stage == _Stage.needsPermission || _stage == _Stage.blocked)) {
      _begin();
    }
  }

  Future<void> _begin() async {
    final c = context.read<StaffController>();
    setState(() => _stage = _Stage.checking);

    setState(() => _stage = _Stage.needsPermission);
    final granted = await ensureTrackingPermissions(context);
    if (!mounted) return;
    if (!granted) {
      await TrackingService.stopAndFlush();
      c.reset();
      await context.read<AuthProvider>().logout();
      if (mounted) await SystemNavigator.pop();
      return;
    }

    // Already has an active session on this account (e.g. app was killed
    // and reopened) — just make sure tracking is running and stop here.
    await c.restore();
    if (!mounted) return;
    if (c.clockedIn) {
      setState(() => _stage = _Stage.active);
      return;
    }

    setState(() => _stage = _Stage.starting);
    final ok = await c.clockIn();
    if (!mounted) return;
    if (ok) {
      setState(() => _stage = _Stage.active);
    } else {
      setState(() {
        _stage = _Stage.error;
        _message = c.error ?? 'Could not start location sharing.';
      });
    }
  }

  Future<void> _logout() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        var isLoggingOut = false;
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => PopScope(
            canPop: !isLoggingOut,
            child: AlertDialog(
              title: const Text('Log out?'),
              content: const Text('Logging out will stop location tracking.'),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: isLoggingOut
                            ? null
                            : () async {
                                setDialogState(() => isLoggingOut = true);
                                try {
                                  await _completeLogout();
                                } finally {
                                  if (dialogContext.mounted) {
                                    Navigator.of(dialogContext).pop();
                                  }
                                }
                              },
                        child: isLoggingOut
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Log out'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextButton(
                        onPressed: isLoggingOut
                            ? null
                            : () => Navigator.of(dialogContext).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _completeLogout() async {
    final c = context.read<StaffController>();
    if (c.clockedIn) {
      setState(() => _stage = _Stage.starting); // reuse as "working" indicator
      await c.clockOut();
    }
    c.reset();
    if (!mounted) return;
    await context.read<AuthProvider>().logout();
  }

  // ---- Rock Paper Scissors logic ----
  /// Rolls the computer's move (hidden from the user) and resets the round
  /// back to the "user must pick" phase.
  void _rollComputerChoice() {
    _computerChoice = _rpsChoices[DateTime.now().microsecondsSinceEpoch % 3];
    _userChoice = null;
    _result = null;
    _rpsPhase = _RpsPhase.picking;
  }

  /// Play again: fresh hidden computer pick, then ask the user to pick first.
  void _startGame() {
    setState(_rollComputerChoice);
  }

  void _pickUserChoice(String choice) {
    final comp = _computerChoice ??
        _rpsChoices[DateTime.now().microsecondsSinceEpoch % 3];

    String result;
    if (comp == choice) {
      result = 'draw';
    } else if ((choice == 'Rock' && comp == 'Scissors') ||
        (choice == 'Paper' && comp == 'Rock') ||
        (choice == 'Scissors' && comp == 'Paper')) {
      result = 'win';
    } else {
      result = 'lose';
    }

    setState(() {
      _computerChoice = comp;
      _userChoice = choice;
      _result = result;
      _rpsPhase = _RpsPhase.result; // move to result phase so it displays
    });
  }

  IconData _rpsIcon(String choice) {
    switch (choice) {
      case 'Rock':
        return Icons.landscape_rounded;
      case 'Paper':
        return Icons.description_rounded;
      case 'Scissors':
        return Icons.content_cut_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final busy = context.watch<StaffController>().busy;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1E1B4B), AppColors.bg],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        user?.name ?? '',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 20),
                      ).animate().fadeIn(),
                    ),
                    IconButton(
                      onPressed: busy ? null : _logout,
                      tooltip: 'Logout',
                      icon: const Icon(Icons.logout_rounded),
                    ),
                  ],
                ),
                const Spacer(),
                _gameWidget(),
                const SizedBox(height: 24),
                // Text(
                //   _statusText(),
                //   textAlign: TextAlign.center,
                //   style: TextStyle(
                //     color: _stage == _Stage.active
                //         ? AppColors.accent
                //         : Colors.white.withOpacity(0.7),
                //     fontSize: 14,
                //   ),
                // ).animate().fadeIn(),
                if (_stage == _Stage.blocked || _stage == _Stage.error) ...[
                  const SizedBox(height: 18),
                  FilledButton(
                      onPressed: _begin, child: const Text('Try again')),
                ],
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- Game UI ----
  Widget _gameWidget() {
    if (_rpsPhase == _RpsPhase.picking) {
      // Computer has already chosen (hidden). Ask the user to pick first.
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Rock · Paper · Scissors',
            style: TextStyle(
                fontWeight: FontWeight.w700, fontSize: 18, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            'Computer has already picked its move.\nYour turn — choose!',
            textAlign: TextAlign.center,
            style:
                TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13.5),
          ),
          const SizedBox(height: 20),
          _choiceButtons(),
        ],
      ).animate().fadeIn();
    }

    // Result view
    final comp = _computerChoice ?? '?';
    final usr = _userChoice ?? '?';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _choiceCard('You', usr, highlight: _result == 'win'),
            const Text('vs',
                style: TextStyle(color: Colors.white54, fontSize: 14)),
            _choiceCard('Computer', comp, highlight: _result == 'lose'),
          ],
        ).animate().fadeIn(),
        const SizedBox(height: 18),
        Text(
          _result == 'win'
              ? 'You win! 🎉'
              : _result == 'lose'
                  ? 'Computer wins 😅'
                  : "It's a draw 🤝",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _result == 'win'
                ? AppColors.accent
                : _result == 'lose'
                    ? AppColors.locationOff
                    : Colors.white70,
          ),
        ).animate().fadeIn(),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _startGame,
          icon: const Icon(Icons.replay_rounded),
          label: const Text('Play again'),
        ),
      ],
    ).animate().fadeIn();
  }

  Widget _choiceButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: _rpsChoices.map((choice) {
        return Column(
          children: [
            Material(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _pickUserChoice(choice),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child:
                      Icon(_rpsIcon(choice), size: 34, color: AppColors.accent),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(choice,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ],
        );
      }).toList(),
    );
  }

  Widget _choiceCard(String label, String choice, {bool highlight = false}) {
    return Column(
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color:
                highlight ? AppColors.accent.withOpacity(0.2) : AppColors.card,
          ),
          child: Icon(_rpsIcon(choice), size: 38, color: AppColors.accent),
        ),
        const SizedBox(height: 8),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 12)),
        Text(choice,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600)),
      ],
    );
  }

  String _statusText() {
    switch (_stage) {
      case _Stage.checking:
        return 'Checking status...';
      case _Stage.needsPermission:
        return 'Requesting location permission...';
      case _Stage.starting:
        return 'Starting location sharing...';
      case _Stage.active:
        return 'Location sharing is active';
      case _Stage.blocked:
        return _message ?? 'Permission required.';
      case _Stage.error:
        return _message ?? 'Something went wrong.';
    }
  }
}
