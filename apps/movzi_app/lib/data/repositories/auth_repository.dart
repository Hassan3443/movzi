import '../api/api_client.dart';
import '../models/requests.dart';
import '../models/user.dart';
import '../models/json_utils.dart';

/// A verified sign-in: the bearer token plus the user it belongs to.
class AuthSession {
  const AuthSession({required this.token, required this.user, this.isNewUser = false});
  final bool isNewUser;

  final String token;
  final User user;
}

class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  Future<OtpRequestResult> requestOtp(String phone) async {
    final Map<String, Object?> body = await _api.post(
      '/auth/otp/request',
      body: OtpRequestBody(phone: phone).toJson(),
    );
    return OtpRequestResult.fromJson(body);
  }

  /// The demo sign-in: POST /demo/session mints a token for a seeded phone with
  /// no OTP, which is what the web demo uses. The backend answers 404 when
  /// MOVZI_DEMO is off, so the caller shows the honest Arabic message instead of
  /// pretending a code was sent.
  Future<AuthSession> demoSession(String phone) async {
    final Map<String, Object?> body = await _api.post(
      '/demo/session',
      body: <String, Object?>{'phone': phone},
    );
    final Map<String, Object?> user = readMap(body['user']);
    return AuthSession(
      token: readString(body['token']),
      user: User.fromJson(user),
    );
  }

  Future<AuthSession> verifyOtp({
    required String requestId,
    required String code,
    required UserRole role,
    String? name,
  }) async {
    final Map<String, Object?> body = await _api.post(
      '/auth/otp/verify',
      body: OtpVerifyBody(
        requestId: requestId,
        code: code,
        role: userRoleToWire(role),
        name: name,
      ).toJson(),
    );
    final Map<String, Object?> user = readMap(body['user']);
    return AuthSession(
      isNewUser: body['isNewUser'] == true,
      token: readString(body['token']),
      user: User.fromJson(user),
    );
  }

  /// The account screen's own facts. Only what is passed is changed, so the
  /// screen can save a name without touching the email.
  Future<User> updateProfile({String? name, String? email}) async {
    final Map<String, Object?> body = await _api.patch('/me', body: <String, Object?>{
      if (name != null) 'name': name,
      if (email != null) 'email': email,
    });
    final Map<String, Object?> user = body.containsKey('user') ? readMap(body['user']) : body;
    return User.fromJson(user);
  }

  /// Sends a code to the number being added and returns the request to verify.
  Future<Map<String, Object?>> requestPhoneChange(String phone) async {
    return _api.post('/me/phone/request', body: <String, Object?>{'phone': phone});
  }

  Future<User> verifyPhoneChange(String requestId, String code) async {
    final Map<String, Object?> body = await _api.post('/me/phone/verify',
        body: <String, Object?>{'requestId': requestId, 'code': code});
    final Map<String, Object?> user = body.containsKey('user') ? readMap(body['user']) : body;
    return User.fromJson(user);
  }

  /// Closing the account. The API refuses while a move is open or money is
  /// owed, and answers with a code this app turns into a sentence.
  Future<void> closeAccount() async {
    await _api.post('/me/close');
  }

  Future<User> me() async {
    final Map<String, Object?> body = await _api.get('/me');
    // Some builds wrap the user; accept both.
    final Map<String, Object?> user = body.containsKey('user') ? readMap(body['user']) : body;
    return User.fromJson(user);
  }
}
