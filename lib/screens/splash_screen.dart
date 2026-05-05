import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:app_settings/app_settings.dart';
import '../services/biometric_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  final _bio = BiometricService();
  final _player = AudioPlayer();
  String _message = 'Verifying identity...';
  bool _showRetry = false;
  late AnimationController _animController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    // Pulse animation for fingerprint icon
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );

    Future.delayed(const Duration(milliseconds: 600), _checkBiometric);
  }

  Future<void> _checkBiometric() async {
    if (!mounted) return;
    setState(() {
      _message = 'Verifying identity...';
      _showRetry = false;
    });

    try {
      final supported = await _bio.isSupported();
      if (!supported) {
        setState(() {
          _message = 'Biometric not supported on this device.';
          _showRetry = false;
        });
        return;
      }

      final hasFingerprint = await _bio.hasEnrolledFingerprint();
      if (!hasFingerprint) {
        setState(() {
          _message = 'No fingerprint enrolled.\nPlease set one up in Settings.';
          _showRetry = true;
        });
        await AppSettings.openAppSettings(type: AppSettingsType.security);
        return;
      }

      final success = await _bio.authenticate();
      if (!mounted) return;

      if (success) {
        try {
          await _player.setAsset('assets/sounds/chame.mp3');
          await _player.play();
          await Future.delayed(const Duration(milliseconds: 800));
        } catch (_) {}
        if (mounted) Navigator.pushReplacementNamed(context, '/auth');
      } else {
        setState(() {
          _message = 'Authentication failed. Try again.';
          _showRetry = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _message = 'Error: ${e.toString()}';
        _showRetry = true;
      });
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1A1A2E), Color(0xFF16213E), Color(0xFF0F3460)],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(flex: 1),

              // ── APP LOGO IMAGE ──
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.deepPurple.withOpacity(0.5),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/logo.png',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        // Fallback if image not found
                        Container(
                          color: Colors.deepPurple.shade800,
                          child: const Icon(
                            Icons.headphones,
                            size: 70,
                            color: Colors.white,
                          ),
                        ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // App name
              const Text(
                'تلاوة',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'راحتك النفسية في القرأن الكريم',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withOpacity(0.6),
                  letterSpacing: 0.5,
                ),
              ),

              const Spacer(flex: 1),

              // Fingerprint section
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 40),
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.1)),
                ),
                child: Column(
                  children: [
                    // Animated fingerprint icon
                    ScaleTransition(
                      scale: _pulseAnimation,
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.deepPurple.withOpacity(0.2),
                          border: Border.all(
                            color: Colors.deepPurple.withOpacity(0.5),
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.fingerprint,
                          size: 50,
                          color: _showRetry
                              ? Colors.red.shade300
                              : Colors.deepPurple.shade200,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Status message
                    Text(
                      _message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: _showRetry
                            ? Colors.red.shade300
                            : Colors.white.withOpacity(0.8),
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Loading or retry button
                    if (!_showRetry)
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.deepPurple.shade200,
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _checkBiometric,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Try Again'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              const Spacer(flex: 1),

              // Bottom version text
              Text(
                'Secured with biometric authentication',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withOpacity(0.3),
                ),
              ),
              SizedBox(height: size.height * 0.03),
            ],
          ),
        ),
      ),
    );
  }
}
