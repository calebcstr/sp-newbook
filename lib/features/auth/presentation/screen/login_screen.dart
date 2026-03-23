import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/auth_bloc.dart';
import 'home_screen.dart';

const _kMaroon = Color(0xFF7B1A1A);
const _kOlive = Color(0xFF6B7A2A);
const _kCream = Color(0xFFF5EDD6);

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => HomeScreen(user: state)),
          );
        } else if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(state.message),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ));
        }
      },
      builder: (context, state) {
        return Scaffold(
          backgroundColor: _kMaroon,
          body: Row(
            children: [
              // ── Olive spine with spiral binding ──────────────────────────
              SizedBox(
                width: 100,
                child: Stack(
                  children: [
                    Container(color: _kOlive),
                    // Spiral coils drawn as a list of white ovals
                    Positioned.fill(
                      child: CustomPaint(painter: _SpiralPainter()),
                    ),
                  ],
                ),
              ),

              // ── Main content ─────────────────────────────────────────────
              Expanded(
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Spacer(flex: 2),

                        // Title
                        const Text(
                          'UPLB NewBook',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Subtitle
                        const Text(
                          'reimagined digital notebook, designed for\nUPLB students & faculty',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontStyle: FontStyle.italic,
                            height: 1.5,
                          ),
                        ),

                        const Spacer(flex: 2),

                        // Login instruction box
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 24),
                          decoration: BoxDecoration(
                            border:
                                Border.all(color: Colors.white54, width: 1.5),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Log-in using your University of the\nPhilippines Google Account',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              height: 1.6,
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Google Sign-In button
                        if (state is AuthLoading)
                          const CircularProgressIndicator(color: Colors.white)
                        else
                          _GoogleSignInButton(
                            onPressed: () => context
                                .read<AuthBloc>()
                                .add(AuthGoogleSignInRequested()),
                          ),

                        const Spacer(flex: 3),
                      ],
                    ),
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

// ── Google Sign-In Button ──────────────────────────────────────────────────────

class _GoogleSignInButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _GoogleSignInButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CustomPaint(painter: _GoogleLogoPainter()),
            ),
            const SizedBox(width: 10),
            const Text(
              'Sign in with Google',
              style: TextStyle(
                color: Color(0xFF3C4043),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Spiral Painter ────────────────────────────────────────────────────────────

class _SpiralPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    const coilHeight = 25.0;
    const coilWidth = 40.0;
    final centerX = size.width;
    double y = 20;

    while (y < size.height) {
      // Draw each coil as an oval arc
      final rect = Rect.fromCenter(
        center: Offset(centerX, y),
        width: coilWidth,
        height: coilHeight * 0.3,
      );
      canvas.drawOval(rect, paint);
      y += coilHeight;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── Google Logo Painter ────────────────────────────────────────────────────────

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)));

    paint.color = const Color(0xFF4285F4);
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width / 2, size.height / 2), paint);
    paint.color = const Color(0xFFEA4335);
    canvas.drawRect(
        Rect.fromLTWH(size.width / 2, 0, size.width / 2, size.height / 2),
        paint);
    paint.color = const Color(0xFFFBBC05);
    canvas.drawRect(
        Rect.fromLTWH(0, size.height / 2, size.width / 2, size.height / 2),
        paint);
    paint.color = const Color(0xFF34A853);
    canvas.drawRect(
        Rect.fromLTWH(
            size.width / 2, size.height / 2, size.width / 2, size.height / 2),
        paint);
    paint.color = Colors.white;
    canvas.drawCircle(
        Offset(size.width / 2, size.height / 2), size.width * 0.28, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}