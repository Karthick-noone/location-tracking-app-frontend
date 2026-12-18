import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../auth/auth_provider.dart';
import '../core/api_client.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../widgets/status_chip.dart';
import 'add_staff_screen.dart';
import 'live_map_screen.dart';
import 'route_history_screen.dart';

class StaffListScreen extends StatefulWidget {
  const StaffListScreen({super.key});

  @override
  State<StaffListScreen> createState() => _StaffListScreenState();
}

class _StaffListScreenState extends State<StaffListScreen> {
  List<StaffInfo>? _staff;
  String? _error;
  Timer? _poll;
  bool _paused = false;
  bool _loading = false;
  String? _lastLoadError;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_paused) _load();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final list = await ApiClient.I.liveStaff();
      if (mounted) {
        setState(() {
          _staff = list;
          _error = null;
        });
      }
      _lastLoadError = null;
    } catch (e) {
      if (mounted) {
        final message = ApiClient.errorMessage(e);
        setState(() => _error = message);
        if (_lastLoadError != message) {
          _lastLoadError = message;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
        }
      }
    } finally {
      _loading = false;
    }
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _push(Widget page) async {
    _paused = true;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _paused = false;
    _load();
  }

  Future<void> _toggleActive(StaffInfo s) async {
    try {
      await ApiClient.I.setActive(s.id, !s.isActive);
      _toast(s.isActive ? '${s.name} disabled' : '${s.name} enabled');
      _load();
    } catch (e) {
      _toast(ApiClient.errorMessage(e));
    }
  }

  Future<void> _resetPassword(StaffInfo s) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('New password for ${s.name}'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'Min 6 characters'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiClient.I.resetPassword(s.id, ctrl.text);
      _toast('Password updated');
    } catch (e) {
      _toast(ApiClient.errorMessage(e));
    }
  }

  Future<void> _deleteStaff(StaffInfo s) async {
    final confirmCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Delete ${s.name}?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This permanently removes the login and all of their saved '
                'location history. This cannot be undone.',
              ),
              const SizedBox(height: 14),
              Text(
                'Type "${s.username}" to confirm',
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(controller: confirmCtrl, onChanged: (_) => setD(() {})),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: confirmCtrl.text == s.username
                  ? () => Navigator.pop(ctx, true)
                  : null,
              style:
                  TextButton.styleFrom(foregroundColor: AppColors.locationOff),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ApiClient.I.deleteStaff(s.id);
      _toast('${s.name} deleted');
      _load();
    } catch (e) {
      _toast(ApiClient.errorMessage(e));
    }
  }

  Future<void> _changeOwnPassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    bool hideC = true, hideN = true;
    String? error;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Change password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: current,
                obscureText: hideC,
                decoration: InputDecoration(
                  hintText: 'Current password',
                  suffixIcon: IconButton(
                    icon: Icon(hideC
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                    onPressed: () => setD(() => hideC = !hideC),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: next,
                obscureText: hideN,
                decoration: InputDecoration(
                  hintText: 'New password (min 6 characters)',
                  suffixIcon: IconButton(
                    icon: Icon(hideN
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                    onPressed: () => setD(() => hideN = !hideN),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirm,
                obscureText: hideN,
                decoration:
                    const InputDecoration(hintText: 'Confirm new password'),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!,
                    style:
                        const TextStyle(color: Colors.redAccent, fontSize: 13)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (current.text.isEmpty || next.text.length < 6) {
                  setD(() => error =
                      'Enter your current password and a new one of 6+ characters');
                  return;
                }
                if (next.text != confirm.text) {
                  setD(() => error = 'New passwords do not match');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ApiClient.I.changeOwnPassword(current.text, next.text);
      _toast('Password changed');
    } catch (e) {
      _toast(ApiClient.errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final list = _staff;
    final live = list?.where((s) => s.status == 'live').length ?? 0;
    final offline = list
            ?.where((s) => s.status == 'offline' || s.status == 'location_off')
            .length ??
        0;
    final off = list
            ?.where((s) => s.status == 'off_duty' || s.status == 'disabled')
            .length ??
        0;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.accent2,
        backgroundColor: AppColors.card,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics()),
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 132,
              backgroundColor: AppColors.bg,
              elevation: 0,
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
              leading: const SizedBox.shrink(),
              leadingWidth: 0,
              flexibleSpace: FlexibleSpaceBar(
                titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Team',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                        letterSpacing: -0.4,
                        color: Colors.white.withOpacity(0.98),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (list != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${list.length}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                background: Container(
                  decoration: BoxDecoration(
                    gradient: AppColors.headerGradient,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(28),
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Subtle decorative glow
                      Positioned(
                        top: -60,
                        right: -40,
                        child: Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                Colors.white.withOpacity(0.18),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -80,
                        left: -30,
                        child: Container(
                          width: 180,
                          height: 180,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                AppColors.accent2.withOpacity(0.25),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.16),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.24),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.groups_2_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  const Spacer(),
                                  PopupMenuButton<String>(
                                    icon: Icon(
                                      Icons.more_horiz_rounded,
                                      color: Colors.white.withOpacity(0.95),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    onSelected: (v) {
                                      if (v == 'password') _changeOwnPassword();
                                      if (v == 'logout')
                                        context.read<AuthProvider>().logout();
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'password',
                                        child: ListTile(
                                          leading:
                                              Icon(Icons.lock_reset_rounded),
                                          title: Text('Change password'),
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'logout',
                                        child: ListTile(
                                          leading: Icon(Icons.logout_rounded),
                                          title: Text('Sign out'),
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Signed in as ${user?.name ?? ''}',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.88),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 0.1,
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
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  children: [
                    _StatCard(
                      label: 'Live',
                      value: live,
                      color: AppColors.live,
                      icon: Icons.sensors_rounded,
                      delay: 0,
                    ),
                    const SizedBox(width: 10),
                    _StatCard(
                      label: 'Offline',
                      value: offline,
                      color: AppColors.offline,
                      icon: Icons.cloud_off_rounded,
                      delay: 60,
                    ),
                    const SizedBox(width: 10),
                    _StatCard(
                      label: 'Off duty',
                      value: off,
                      color: AppColors.offDuty,
                      icon: Icons.bedtime_rounded,
                      delay: 120,
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.offline.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                      border:
                          Border.all(color: AppColors.offline.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            color: AppColors.offline, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: AppColors.offline,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (list == null)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.accent2),
                ),
              )
            else if (list.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyState(),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 120),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.78,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _card(list[i])
                        .animate()
                        .fadeIn(
                            delay: (40 * (i > 10 ? 10 : i)).ms,
                            duration: 320.ms)
                        .slideY(begin: 0.12, curve: Curves.easeOutCubic),
                    childCount: list.length,
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FloatingActionButton.extended(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onPressed: () async {
            _paused = true;
            final added = await Navigator.push<bool>(
              context,
              MaterialPageRoute(builder: (_) => const AddStaffScreen()),
            );
            _paused = false;
            if (added == true) {
              _toast('Staff added');
            }
            _load();
          },
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text(
            'Add staff',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _card(StaffInfo s) {
    final c = AppColors.forStatus(s.status);
    final initials = s.name.isNotEmpty ? s.name[0].toUpperCase() : '?';
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.withOpacity(0.28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _push(LiveMapScreen(staff: s)),
          child: Stack(
            children: [
              // Status ribbon (left accent)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 4,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        c,
                        c.withOpacity(0.35),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: c.withOpacity(0.35),
                                blurRadius: 10,
                                spreadRadius: -2,
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                            radius: 21,
                            backgroundColor: c.withOpacity(0.18),
                            child: Text(
                              initials,
                              style: TextStyle(
                                color: c,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          icon: Icon(
                            Icons.more_vert_rounded,
                            color: Colors.white.withOpacity(0.55),
                          ),
                          onSelected: (v) {
                            if (v == 'history')
                              _push(RouteHistoryScreen(staff: s));
                            if (v == 'toggle') _toggleActive(s);
                            if (v == 'password') _resetPassword(s);
                            if (v == 'delete') _deleteStaff(s);
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'history',
                              child: ListTile(
                                leading: Icon(Icons.route_rounded),
                                title: Text('Route history'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            PopupMenuItem(
                              value: 'toggle',
                              child: ListTile(
                                leading: Icon(s.isActive
                                    ? Icons.block_rounded
                                    : Icons.check_circle_outline_rounded),
                                title: Text(s.isActive
                                    ? 'Disable login'
                                    : 'Enable login'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'password',
                              child: ListTile(
                                leading: Icon(Icons.lock_reset_rounded),
                                title: Text('Reset password'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            const PopupMenuDivider(),
                            PopupMenuItem(
                              value: 'delete',
                              child: ListTile(
                                leading: Icon(Icons.delete_outline_rounded,
                                    color: AppColors.locationOff),
                                title: Text(
                                  'Delete staff',
                                  style:
                                      TextStyle(color: AppColors.locationOff),
                                ),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '@${s.username}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.48),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StatusChip(status: s.status),
                        const SizedBox(height: 6),
                        Container(
                          constraints: const BoxConstraints(maxWidth: 92),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.access_time_rounded,
                                size: 11,
                                color: Colors.white.withOpacity(0.5),
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  s.lastSeenAt == null
                                      ? 'never'
                                      : timeAgo(s.lastSeenAt),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.6),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Premium stat card                                                  */
/* ------------------------------------------------------------------ */

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    this.delay = 0,
  });

  final String label;
  final int value;
  final Color color;
  final IconData icon;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.card,
              Color.lerp(AppColors.card, color, 0.06)!,
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withOpacity(0.22)),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.08),
              blurRadius: 16,
              spreadRadius: -4,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 15, color: color),
                ),
                const Spacer(),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withOpacity(0.6),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '$value',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: color,
                height: 1.0,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.6),
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ).animate().fadeIn(delay: delay.ms, duration: 300.ms).slideY(begin: 0.1),
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Empty state                                                        */
/* ------------------------------------------------------------------ */

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 40, 32, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.accent2.withOpacity(0.16),
                  AppColors.accent2.withOpacity(0.02),
                ],
              ),
            ),
            child: Icon(
              Icons.groups_2_outlined,
              size: 44,
              color: Colors.white.withOpacity(0.4),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'No staff yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap "Add staff" to create the first login.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.55),
              fontSize: 13,
            ),
          ),
        ],
      ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.08),
    );
  }
}
