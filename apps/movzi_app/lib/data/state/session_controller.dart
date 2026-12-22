import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../local/session_store.dart';
import '../models/requests.dart';
import '../models/user.dart';
import '../repositories/auth_repository.dart';
import 'providers.dart';

enum SessionStatus { booting, signedOut, signedIn }

class SessionState {
  const SessionState({
    required this.status,
    this.user,
    this.token,
    this.error,
    this.busy = false,
  });

  const SessionState.booting()
      : status = SessionStatus.booting,
        user = null,
        token = null,
        error = null,
        busy = false;

  const SessionState.signedOut({this.error})
      : status = SessionStatus.signedOut,
        user = null,
        token = null,
        busy = false;

  final SessionStatus status;
  final User? user;
  final String? token;
  final Object? error;
  final bool busy;

  bool get isSignedIn => status == SessionStatus.signedIn && user != null;

  SessionState copyWith({
    SessionStatus? status,
    User? user,
    String? token,
    Object? error,
    bool? busy,
    bool clearError = false,
  }) {
    return SessionState(
      status: status ?? this.status,
      user: user ?? this.user,
      token: token ?? this.token,
      error: clearError ? null : (error ?? this.error),
      busy: busy ?? this.busy,
    );
  }
}

/// Owns sign-in. The token goes into [TokenHolder] before any repository call
/// so the very next request is authenticated, and is persisted so a driver
/// reopening the app in a dead zone stays signed in.
class SessionController extends StateNotifier<SessionState> {
  SessionController({
    required AuthRepository auth,
    required SessionStore store,
    required TokenHolder holder,
  })  : _auth = auth,
        _store = store,
        _holder = holder,
        super(const SessionState.booting()) {
    _restore();
  }

  final AuthRepository _auth;
  final SessionStore _store;
  final TokenHolder _holder;

  Future<void> _restore() async {
    final StoredSession? stored = await _store.load();
    if (stored == null) {
      state = const SessionState.signedOut();
      return;
    }
    _holder.set(stored.token);
    final Map<String, Object?>? rawUser = stored.user;
    if (rawUser != null) {
      try {
        state = SessionState(
          status: SessionStatus.signedIn,
          user: User.fromJson(rawUser),
          token: stored.token,
        );
      } on Object {
        state = const SessionState.signedOut();
        return;
      }
    } else {
      state = const SessionState.signedOut();
      return;
    }
    // Refresh in the background: a stale name or a newly approved KYC shows
    // up without blocking the first frame.
    await refreshMe();
  }

  Future<OtpRequestResult?> requestOtp(String phone) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final OtpRequestResult result = await _auth.requestOtp(phone);
      state = state.copyWith(busy: false);
      return result;
    } on Object catch (error) {
      state = state.copyWith(busy: false, error: error);
      return null;
    }
  }

  /// Returns true when the code was accepted and the session is live.
  Future<bool> verifyOtp({
    required String requestId,
    required String code,
    required UserRole role,
    String? name,
  }) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final AuthSession session = await _auth.verifyOtp(
        requestId: requestId,
        code: code,
        role: role,
        name: name,
      );
      _holder.set(session.token);
      await _store.save(token: session.token, user: session.user.toJson());
      // A name on the verification step means this is a registration, not a
      // sign-in. Only a new account is asked the personal-or-business question
      // (spec section 4); an existing customer is never interrupted by it.
      if (name != null && name.trim().isNotEmpty) {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool('movzi.newAccount.${session.user.phone}', true);
      }
      state = SessionState(
        status: SessionStatus.signedIn,
        user: session.user,
        token: session.token,
      );
      return true;
    } on Object catch (error) {
      state = state.copyWith(busy: false, error: error);
      return false;
    }
  }

  /// Demo sign-in for a seeded phone. Same session shape as the OTP path, so
  /// everything downstream cannot tell the difference. Returns the error so the
  /// screen can say why in Arabic: a 404 means this server has the demo off.
  /// The hosted demo's door. Bounded: the demo runs on a free instance that sleeps
  /// when nobody is using it, so the first call of the day can take half a minute.
  /// A call that never answers must end in a message, not in a button that stays
  /// disabled for ever (Hassan, December 19).
  Future<Object?> demoSignIn(String phone,
      {Duration timeout = const Duration(seconds: 60)}) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final AuthSession session = await _auth.demoSession(phone).timeout(timeout);
      _holder.set(session.token);
      await _store.save(token: session.token, user: session.user.toJson());
      state = SessionState(
        status: SessionStatus.signedIn,
        user: session.user,
        token: session.token,
      );
      return null;
    } on Object catch (error) {
      state = state.copyWith(busy: false, error: error);
      return error;
    }
  }

  Future<void> refreshMe() async {
    if (_holder.token == null) {
      return;
    }
    try {
      final User user = await _auth.me();
      await _store.saveUser(user.toJson());
      state = state.copyWith(user: user);
    } on Object {
      // Keep the cached user: a dead zone at 6am must not sign a driver out.
    }
  }

  /// Saves the two facts the account screen owns and keeps the cached user in
  /// step, so the greeting and the profile card change without a restart.
  Future<Object?> saveProfile({String? name, String? email}) async {
    try {
      final User user = await _auth.updateProfile(name: name, email: email);
      await _store.saveUser(user.toJson());
      state = state.copyWith(user: user);
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  Future<Map<String, Object?>> requestPhoneChange(String phone) =>
      _auth.requestPhoneChange(phone);

  /// The number is the login, so the cache follows it: the profile card and the
  /// stored session both carry the new one from here on.
  Future<Object?> verifyPhoneChange(String requestId, String code) async {
    try {
      final User user = await _auth.verifyPhoneChange(requestId, code);
      await _store.saveUser(user.toJson());
      state = state.copyWith(user: user);
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  /// Close the account, then leave it. A refusal comes back as the error so
  /// the dialog can say which blocker it hit instead of a code.
  Future<Object?> closeAccount() async {
    try {
      await _auth.closeAccount();
      await signOut();
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  Future<void> signOut() async {
    _holder.clear();
    await _store.clear();
    state = const SessionState.signedOut();
  }

  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }
}

final StateNotifierProvider<SessionController, SessionState> sessionProvider =
    StateNotifierProvider<SessionController, SessionState>((Ref ref) {
  return SessionController(
    auth: ref.watch(authRepositoryProvider),
    store: ref.watch(sessionStoreProvider),
    holder: ref.watch(tokenHolderProvider),
  );
});

/// The signed-in user, or null. Screens read this instead of digging into the
/// session state for one field.
final Provider<User?> currentUserProvider = Provider<User?>((Ref ref) {
  return ref.watch(sessionProvider).user;
});
