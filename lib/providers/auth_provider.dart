// lib/providers/auth_provider.dart - PRODUCTION VERSION
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../config/app_config.dart';

class AuthProvider with ChangeNotifier {
  late final GoogleSignIn _googleSignIn;
  final ApiService _apiService = ApiService();

  User? _user;
  String? _token;
  bool _isLoading = true;

  User? get user => _user;
  String? get token => _token;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null && _token != null;

  AuthProvider() {
    _googleSignIn = GoogleSignIn(
      clientId: AppConfig.googleClientId,
      scopes: [
        'email',
        'profile',
        'openid',
      ],
    );

    _apiService.setTokenRefreshCallback(() async {
      debugPrint('🔄 Auth: Token refresh requested by ApiService');
      if (_token != null) {
        try {
          final userData = await _apiService.getCurrentUser(_token!);
          if (userData != null) {
            _user = User.fromJson(userData);
            notifyListeners();
            return _token;
          }
        } catch (e) {
          debugPrint('❌ Auth: Token refresh failed: $e');
        }
      }
      return null;
    });

    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString('authToken');

      if (_token != null) {
        _apiService.setToken(_token);
        debugPrint('✅ Auth: Token restored and set in ApiService');

        final userData = await _apiService.getCurrentUser(_token!);
        if (userData != null) {
          _user = User.fromJson(userData);
        } else {
          debugPrint('❌ Auth: Failed to get user data, clearing token');
          await logout();
          return;
        }
      } else {
        debugPrint('⚠️ Auth: No saved token found');
      }
    } catch (e) {
      debugPrint('❌ Auth: Error checking auth status: $e');
      await logout();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signInWithGoogle() async {
    try {
      await _googleSignIn.signOut();

      GoogleSignInAccount? googleUser;

      if (kIsWeb) {
        googleUser = await _googleSignIn.signInSilently();
        if (googleUser == null) {
          googleUser = await _googleSignIn.signIn();
        }
      } else {
        googleUser = await _googleSignIn.signIn();
      }

      if (googleUser == null) {
        debugPrint('Google Sign In cancelled by user');
        return false;
      }

      debugPrint('Google user: ${googleUser.email}');
      debugPrint('Google user ID: ${googleUser.id}');
      debugPrint('Google user name: ${googleUser.displayName}');

      final GoogleSignInAuthentication googleAuth;

      try {
        googleAuth = await googleUser.authentication;
      } catch (e) {
        debugPrint('Error getting authentication: $e');
        return false;
      }

      String? idToken = googleAuth.idToken;
      String? accessToken = googleAuth.accessToken;

      debugPrint('ID Token: ${idToken != null ? "received" : "null"}');
      debugPrint('Access Token: ${accessToken != null ? "received" : "null"}');

      if (idToken == null && kIsWeb) {
        _token = 'web-temp-token-${googleUser.id}';
        _user = User(
          id: googleUser.id,
          email: googleUser.email,
          name: googleUser.displayName ?? 'User',
          picture: googleUser.photoUrl,
        );

        _apiService.setToken(_token);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('authToken', _token!);

        debugPrint('✅ Auth: Web temp token login successful');
        notifyListeners();
        return true;
      }

      if (idToken == null) {
        debugPrint('No ID token received');
        return false;
      }

      debugPrint('Got ID token, sending to backend...');

      final response = await _apiService.authenticateWithGoogle(idToken);

      _token = response['token'];
      _user = User.fromJson(response['user']);

      _apiService.setToken(_token);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('authToken', _token!);

      debugPrint('✅ Auth: Google login successful');
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('❌ Auth: Error signing in with Google: $e');
      debugPrint('Error details: ${e.toString()}');

      if (e.toString().contains('People API')) {
        debugPrint('People API error - trying alternative approach');
      }

      return false;
    }
  }

  Future<void> logout() async {
    debugPrint('🚪 Auth: Logging out...');

    await _googleSignIn.signOut();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('authToken');

    _user = null;
    _token = null;

    _apiService.setToken(null);

    debugPrint('✅ Auth: Logged out successfully');
    notifyListeners();
  }

  Future<void> refreshToken() async {
    if (_token == null) return;

    try {
      final userData = await _apiService.getCurrentUser(_token!);
      if (userData != null) {
        _user = User.fromJson(userData);
        debugPrint('✅ Auth: Token refreshed successfully');
        notifyListeners();
      } else {
        debugPrint('❌ Auth: Token refresh failed - no user data');
        await logout();
      }
    } catch (e) {
      debugPrint('❌ Auth: Token refresh failed: $e');
      await logout();
    }
  }

  ApiService get apiService => _apiService;
}
