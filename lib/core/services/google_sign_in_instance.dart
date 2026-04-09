import 'package:google_sign_in/google_sign_in.dart';

/// Single shared GoogleSignIn instance for the whole app.
/// clientId, email, profile and openid are handled automatically
/// via GIDClientID in Info.plist — do not specify them here.
final GoogleSignIn sharedGoogleSignIn = GoogleSignIn();
