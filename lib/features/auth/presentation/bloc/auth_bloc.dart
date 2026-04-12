import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../shared/services/sync_preferences_service.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;
  final SyncPreferencesService _syncPrefs;

  AuthBloc({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    SyncPreferencesService? syncPrefs,
  })  : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ??
            GoogleSignIn(scopes: googleScopes),
        _syncPrefs = syncPrefs ?? SyncPreferencesService(),
        super(AuthInitial()) {
    on<AuthStarted>(_onAuthStarted);
    on<AuthGoogleSignInRequested>(_onGoogleSignInRequested);
    on<AuthSignOutRequested>(_onSignOutRequested);
  }

  /// Expose the GoogleSignIn instance so the classroom sync module can
  /// reuse the same signed-in session to call Classroom / Drive APIs.
  GoogleSignIn get googleSignIn => _googleSignIn;

  // ── Check existing session on app start ───────────────────────────────────
  Future<void> _onAuthStarted(
      AuthStarted event, Emitter<AuthState> emit) async {
    final user = _firebaseAuth.currentUser;
    if (user != null) {
      emit(AuthAuthenticated(
        userId: user.uid,
        displayName: user.displayName ?? 'UPLB Student',
        email: user.email ?? '',
        photoUrl: user.photoURL,
      ));
    } else {
      emit(AuthUnauthenticated());
    }
  }

  // ── Google Sign-In ─────────────────────────────────────────────────────────
  Future<void> _onGoogleSignInRequested(
      AuthGoogleSignInRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        // User cancelled sign-in
        emit(AuthUnauthenticated());
        return;
      }

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential =
          await _firebaseAuth.signInWithCredential(credential);
      final user = userCredential.user!;

      final hasInitialSync =
          await _syncPrefs.hasCompletedInitialSync(user.uid);

      emit(AuthAuthenticated(
        userId: user.uid,
        displayName: user.displayName ?? 'UPLB Student',
        email: user.email ?? '',
        photoUrl: user.photoURL,
        isNewUser: !hasInitialSync,
      ));
    } catch (e) {
      emit(AuthError('Sign-in failed. Please try again.\n$e'));
    }
  }

  // ── Sign Out ───────────────────────────────────────────────────────────────
  Future<void> _onSignOutRequested(
      AuthSignOutRequested event, Emitter<AuthState> emit) async {
    await _googleSignIn.signOut();
    await _firebaseAuth.signOut();
    emit(AuthUnauthenticated());
  }
  
}
