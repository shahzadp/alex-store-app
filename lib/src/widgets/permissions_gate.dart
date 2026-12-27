/// First-launch onboarding and permissions gate.
///
/// Both permissions are asked once before the shop opens: precise location so
/// every WhatsApp order carries an accurate delivery map link, and
/// "install unknown apps" so updates install inside Alex Store instead of
/// sending the shopper to a browser. Returning from Android Settings re-checks
/// automatically.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../services/location_service.dart';
import '../services/startup_permissions.dart';
import '../theme.dart';

class PermissionsGate extends StatefulWidget {
  const PermissionsGate({super.key, required this.child});

  final Widget child;

  @override
  State<PermissionsGate> createState() => _PermissionsGateState();
}

class _PermissionsGateState extends State<PermissionsGate>
    with WidgetsBindingObserver {
  bool? _location;
  bool? _install;
  bool _busy = false;
  bool _warmed = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final result = await StartupPermissions.check();
    if (!mounted) return;
    setState(() {
      _location = result.location;
      _install = result.install;
    });
    if (result.location && result.install && !_warmed) {
      _warmed = true;
      unawaited(LocationService.warm());
    }
  }

  Future<void> _requestLocation() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final outcome = await StartupPermissions.requestLocation();
    // The permission dialog resolves on resume; a short beat lets the OS
    // settle before the first re-check.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await _refresh();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (outcome == 'unavailable') {
        _message = 'Could not open location settings. Try again.';
      } else if (_location != true) {
        _message = 'Precise location is needed to continue.';
      }
    });
  }

  Future<void> _requestInstall() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final opened = await StartupPermissions.openInstallSettings();
    await _refresh();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!opened) _message = 'Could not open install settings. Try again.';
    });
  }

  Widget _step({
    required int number,
    required IconData icon,
    required String title,
    required String body,
    required bool granted,
    required String action,
    required Future<void> Function() onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: StoreTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: granted ? StoreTheme.whatsapp.withValues(alpha: 0.45) : StoreTheme.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D1D1F),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: StoreTheme.inkAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: StoreTheme.ink,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (granted)
                const Icon(Icons.check_circle_rounded,
                    size: 22, color: StoreTheme.whatsapp)
              else
                Text(
                  'Step $number',
                  style: const TextStyle(
                    color: StoreTheme.inkMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              color: StoreTheme.inkMuted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          if (!granted) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: StoreTheme.accent,
                  foregroundColor: StoreTheme.onAccent,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  action,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_location == true && _install == true) return widget.child;

    // This gate is the root widget: it must supply its own MaterialApp so
    // Scaffold, Directionality, Theme and buttons have an ancestor.
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: StoreTheme.dark(),
      home: Scaffold(
        backgroundColor: StoreTheme.bg,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 56,
                          height: 56,
                          child: CustomPaint(painter: _BrandMarkPainter()),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Alex Store',
                                style: TextStyle(
                                  color: StoreTheme.ink,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'One store, multiple products',
                                style: TextStyle(
                                  color: StoreTheme.inkMuted,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),
                    const Text(
                      'Before you shop',
                      style: TextStyle(
                        color: StoreTheme.ink,
                        fontSize: 32,
                        fontWeight: FontWeight.w600,
                        height: 1.12,
                        letterSpacing: -0.02,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Two quick permissions keep your delivery location '
                      'accurate and let updates install inside the app. '
                      'You only see this once.',
                      style: TextStyle(
                        color: StoreTheme.inkMuted,
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 26),
                    _step(
                      number: 1,
                      icon: Icons.my_location_rounded,
                      title: 'Precise location',
                      body: 'Adds a delivery map link to your WhatsApp order '
                          'message. Nothing is sent until you tap Send.',
                      granted: _location == true,
                      action: 'Allow precise location',
                      onTap: _requestLocation,
                    ),
                    const SizedBox(height: 12),
                    _step(
                      number: 2,
                      icon: Icons.system_update_rounded,
                      title: 'Install app updates',
                      body: 'Lets Alex Store install newer versions in-app '
                          'instead of opening a browser.',
                      granted: _install == true,
                      action: 'Allow updates in settings',
                      onTap: _requestInstall,
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        _message!,
                        style: const TextStyle(
                            color: StoreTheme.error, fontSize: 13.5),
                      ),
                    ],
                    const SizedBox(height: 20),
                    const Center(
                      child: Text(
                        'Asked once · Your location stays on your device',
                        style: TextStyle(
                          color: StoreTheme.inkMuted,
                          fontSize: 12.5,
                        ),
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
}

/// The approved "A, forward" launcher mark, drawn on the dark onboarding page.
class _BrandMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;
    canvas.scale(s, s);

    canvas.drawCircle(
      const Offset(256, 244),
      190,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF2C2C2E),
    );

    final a = Path()
      ..moveTo(256, 112)
      ..lineTo(160, 366)
      ..lineTo(204, 366)
      ..lineTo(222, 314)
      ..lineTo(290, 314)
      ..lineTo(308, 366)
      ..lineTo(352, 366)
      ..close()
      ..moveTo(238, 276)
      ..lineTo(256, 220)
      ..lineTo(274, 276)
      ..close();
    canvas.drawPath(a, Paint()..color = const Color(0xFFF5F5F7));

    final green = Paint()
      ..color = const Color(0xFF25D366)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(const Offset(150, 392), const Offset(296, 392), green);
    final arrow = Path()
      ..moveTo(280, 366)
      ..lineTo(310, 392)
      ..lineTo(280, 418);
    canvas.drawPath(arrow, green);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
