part of 'auth_bloc.dart';

abstract class AuthState {}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {
  final String userId;
  final String displayName;
  final String email;
  final String? photoUrl;
  final bool isNewUser;

  AuthAuthenticated({
    required this.userId,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.isNewUser = false,
  });
}

class AuthUnauthenticated extends AuthState {}

class AuthError extends AuthState {
  final String message;
  AuthError(this.message);
}
