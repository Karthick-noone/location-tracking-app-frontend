import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'admin/staff_list_screen.dart';
import 'auth/auth_provider.dart';
import 'auth/login_screen.dart';
import 'core/api_client.dart';
import 'core/theme.dart';
import 'staff/permission_flow.dart';
import 'staff/staff_controller.dart';
import 'staff/tracking_gate_screen.dart';
import 'staff/tracking_service.dart';

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TrackingService.initialize();

  final auth = AuthProvider();
  final staff = StaffController();
  await auth.restore();

  // Token expired or account disabled: back to login from anywhere.
  ApiClient.I.onUnauthorized = () {
    staff.reset();
    auth.logout();
    navKey.currentState?.popUntil((r) => r.isFirst);
  };

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider.value(value: staff),
    ],
    child: const App(),
  ));
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GTA 7',
      debugShowCheckedModeBanner: false,
      navigatorKey: navKey,
      theme: buildTheme(),
      home: Consumer<AuthProvider>(
        builder: (_, auth, __) {
          if (auth.loading) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          final u = auth.user;
          if (u == null) return const LoginScreen();
          // Same APK, different screens by role returned from the server.
          return u.isAdmin
              ? const StaffListScreen()
              : const _StaffPermissionGate();
        },
      ),
    );
  }
}

class _StaffPermissionGate extends StatefulWidget {
  const _StaffPermissionGate();

  @override
  State<_StaffPermissionGate> createState() => _StaffPermissionGateState();
}

class _StaffPermissionGateState extends State<_StaffPermissionGate> {
  bool _granted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPermissions());
  }

  Future<void> _checkPermissions() async {
    final granted = await ensureTrackingPermissions(context);
    if (!mounted) return;
    if (granted) {
      setState(() => _granted = true);
      return;
    }

    await TrackingService.stopAndFlush();
    if (!mounted) return;
    context.read<StaffController>().reset();
    await context.read<AuthProvider>().logout();
    if (mounted) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_granted) return const TrackingGateScreen();
    return const Scaffold(
      backgroundColor: AppColors.bg,
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
