import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import '../bloc/auth_bloc.dart';
import 'home_screen.dart';
import '../../../classroom_sync/screen/classroom_sync_screen.dart';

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
          if (state.isNewUser) {
            // First-time user → classroom selection & initial sync
            final googleSignIn =
                context.read<AuthBloc>().googleSignIn;
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => ClassroomSyncScreen(
                  userId: state.userId,
                  googleSignIn: googleSignIn,
                  isInitialSync: true,
                ),
              ),
            );
          } else {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => HomeScreen(user: state)),
            );
          }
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
                    Container(color: Colors.white),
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
                        Text(
                          'NewBook',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.hedvigLettersSerif(
                            color: Colors.white,
                            fontSize: 70,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),

                        // Subtitle
                        Text(
                          'Reimagined digital notebook, designed for students',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.hedvigLettersSerif(
                            color: Colors.white.withValues(alpha: 0.7),                    
                            fontSize: 20,                        
                            height: 1.5,
                          ),
                        ),

                        const Spacer(flex: 1),

                        // Login instruction box
                        Container(
                          width: 360,
                          height: 380,                        
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 24),
                          decoration: BoxDecoration(
                            border:
                                Border.all(color: Colors.white54, width: 1.5),
                            borderRadius: BorderRadius.circular(6),
                            color: Colors.white,
                          ),
                          child: Column(
                            children: [ 
                              Text(
                            'Use your Google Mail account to continue.\nNew users will be set up automatically.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.dmSans(
                              color: Colors.black,
                              fontSize: 15,
                              height: 1.6,
                              ),
                            ),                                                    
                            // Google Sign-In button
                              if (state is AuthLoading)
                                const CircularProgressIndicator(color: Colors.white)
                              else
                                _GoogleSignInButton(
                                  onPressed: () => context
                                  .read<AuthBloc>()
                                  .add(AuthGoogleSignInRequested()),
                                ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [      
                                  const SizedBox(width: 25, height: 0),                             
                                  //make it so the icon's position is static and doesn't shift regardless of the text length
                                  const HugeIcon(
                                  icon: HugeIcons.strokeRoundedCheckmarkBadge01,
                                  color: _kOlive,
                                  size:20
                                  ),                                    
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                    'Syncs with Google Classroom automatically',
                                    style: GoogleFonts.dmSans(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    fontSize: 15,
                                    height: 1.6,
                                    ),                                    
                                  )
                                  )
                            ],),
                              SizedBox(height: 10),
                              Row(                
                                mainAxisAlignment: MainAxisAlignment.center,                            
                                children: [ 
                                  const SizedBox(width: 25, height: 0),                                  
                                  //make it so the icon's position is static and doesn't shift regardless of the text length
                                  const HugeIcon(
                                  icon: HugeIcons.strokeRoundedCheckmarkBadge01,
                                  color: _kOlive,
                                  size:20
                                  ),                                    
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                    'Notebooks, documents, and materials all in one place',
                                    style: GoogleFonts.dmSans(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    fontSize: 15,
                                    height: 1.6,
                                    ),                                    
                                  )
                                  )
                            ],),                        
                          ]
                        ),
                        ),
                        const Spacer(flex: 4),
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
      child: Image.asset(
        'assets/icons/ios_light_sq_ctn@2x.png',
        width: 250,
        height: 150,
        fit: BoxFit.contain,
      ),
    );
    }
}

// ── Spiral Painter ────────────────────────────────────────────────────────────

class _SpiralPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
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

// // ── Google Logo Painter ────────────────────────────────────────────────────────

// class _GoogleLogoPainter extends CustomPainter {
//   @override
//   void paint(Canvas canvas, Size size) {
//     final paint = Paint()..style = PaintingStyle.fill;
//     final rect = Rect.fromLTWH(0, 0, size.width, size.height);
//     canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)));

//     paint.color = const Color(0xFF4285F4);
//     canvas.drawRect(
//         Rect.fromLTWH(0, 0, size.width / 2, size.height / 2), paint);
//     paint.color = const Color(0xFFEA4335);
//     canvas.drawRect(
//         Rect.fromLTWH(size.width / 2, 0, size.width / 2, size.height / 2),
//         paint);
//     paint.color = const Color(0xFFFBBC05);
//     canvas.drawRect(
//         Rect.fromLTWH(0, size.height / 2, size.width / 2, size.height / 2),
//         paint);
//     paint.color = const Color(0xFF34A853);
//     canvas.drawRect(
//         Rect.fromLTWH(
//             size.width / 2, size.height / 2, size.width / 2, size.height / 2),
//         paint);
//     paint.color = Colors.white;
//     canvas.drawCircle(
//         Offset(size.width / 2, size.height / 2), size.width * 0.28, paint);
//   }

//   @override
//   bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
// }