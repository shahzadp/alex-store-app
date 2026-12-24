/// The first-launch gate for precise location and in-app update permission.
///
/// Both are requested once before the store opens: precise location so every
/// WhatsApp order carries an accurate delivery map link, and "install unknown
/// apps" so updates install inside Alex Store rather than needing a browser.
/// Returning from Android Settings re-checks automatically.
library;

import 'dart:async';

import 'package:flutter/material.dart';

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

  Widget _row({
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
        border: Border.all(color: StoreTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 22, color: StoreTheme.inkAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: StoreTheme.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (granted)
                const Icon(Icons.check_circle_rounded,
                    size: 22, color: StoreTheme.whatsapp),
            ],
          ),
          const SizedBox(height: 8),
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
                child: Text(action),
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

    // While the first check is in flight, show the dark backdrop rather than
    // flashing the shop for a frame.
    return Scaffold(
      backgroundColor: StoreTheme.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: StoreTheme.bg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: StoreTheme.line),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            const Text(
                              'A',
                              style: TextStyle(
                                color: StoreTheme.ink,
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                                height: 1,
                              ),
                            ),
                            Positioned(
                              bottom: 6,
                              child: Icon(Icons.arrow_forward_rounded,
                                  size: 14, color: StoreTheme.whatsapp),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Alex Store',
                        style: TextStyle(
                          color: StoreTheme.ink,
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Two things before you shop',
                    style: TextStyle(
                      color: StoreTheme.ink,
                      fontSize: 30,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      letterSpacing: -0.02,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Both are asked once. They keep delivery location accurate '
                    'and updates installed inside the app.',
                    style: TextStyle(
                      color: StoreTheme.inkMuted,
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _row(
                    icon: Icons.my_location_rounded,
                    title: 'Precise location',
                    body: 'Adds your delivery location link to the WhatsApp '
                        'order message. Only shared when you tap Send.',
                    granted: _location == true,
                    action: 'Allow precise location',
                    onTap: _requestLocation,
                  ),
                  const SizedBox(height: 12),
                  _row(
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
