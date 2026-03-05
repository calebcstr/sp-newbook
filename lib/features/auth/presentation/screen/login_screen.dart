import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/auth_bloc.dart';
import 'home_screen.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _LoginView();
  }
}

class _LoginView extends StatelessWidget {
  const _LoginView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => HomeScreen(user: state, authBloc: context.read<AuthBloc>()),  
          ));
        } else if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: Colors.red.shade700,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      },
      builder: (context, state) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                children: [
                  const Spacer(flex: 2),

                  // ── Logo / Branding ──────────────────────────────────────
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A73E8),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1A73E8).withOpacity(0.3),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.menu_book_rounded,
                      color: Colors.white,
                      size: 44,
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'NewBook',
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF202124),
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'A University-based Digital Notebook w/ Google Classroom Integration',
                    style: TextStyle(
                      fontSize: 16,
                      color: Color(0xFF5F6368),
                      fontWeight: FontWeight.w400,
                    ),
                  ),

                  const Spacer(flex: 2),

                  // ── Feature highlights ───────────────────────────────────
                  _FeatureRow(
                    icon: Icons.edit_note_rounded,
                    label: 'Stylus-enabled note-taking',
                  ),
                  const SizedBox(height: 16),
                  _FeatureRow(
                    icon: Icons.picture_as_pdf_rounded,
                    label: 'PDF annotation',
                  ),
                  const SizedBox(height: 16),
                  _FeatureRow(
                    icon: Icons.sync_rounded,
                    label: 'Google Classroom sync',
                  ),

                  const Spacer(flex: 3),

                  // ── Sign In Button ───────────────────────────────────────
                  if (state is AuthLoading)
                    const CircularProgressIndicator(
                      color: Color(0xFF1A73E8),
                    )
                  else
                    _GoogleSignInButton(
                      onPressed: () => context
                          .read<AuthBloc>()
                          .add(AuthGoogleSignInRequested()),
                    ),

                  const SizedBox(height: 20),
                  const Text(
                    'Sign in with your Google account',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF80868B),
                    ),
                  ),

                  const Spacer(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Feature Row Widget ─────────────────────────────────────────────────────────

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeatureRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF1A73E8).withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: const Color(0xFF1A73E8), size: 20),
        ),
        const SizedBox(width: 16),
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            color: Color(0xFF3C4043),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// ── Google Sign-In Button ──────────────────────────────────────────────────────

class _GoogleSignInButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _GoogleSignInButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFDADCE0), width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Google 'G' logo using colored squares
            // SizedBox(
            //   width: 22,
            //   height: 22,
            //   child: CustomPaint(painter: _GoogleLogoPainter()),
            // ),
            // const SizedBox(width: 12),
            const Text(
              'Continue with Google',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF3C4043),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Google Logo Painter ────────────────────────────────────────────────────────

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);

    // Draw circular clip
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)));

    // Blue (top-left)
    paint.color = const Color(0xFF4285F4);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width / 2, size.height / 2), paint);

    // Red (top-right)
    paint.color = const Color(0xFFEA4335);
    canvas.drawRect(Rect.fromLTWH(size.width / 2, 0, size.width / 2, size.height / 2), paint);

    // Yellow (bottom-left)
    paint.color = const Color(0xFFFBBC05);
    canvas.drawRect(Rect.fromLTWH(0, size.height / 2, size.width / 2, size.height / 2), paint);

    // Green (bottom-right)
    paint.color = const Color(0xFF34A853);
    canvas.drawRect(Rect.fromLTWH(size.width / 2, size.height / 2, size.width / 2, size.height / 2), paint);

    // White center circle
    paint.color = Colors.white;
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), size.width * 0.28, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
