import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SubscriptionStatus {
  final bool allowed;
  final String message;
  final String? expireDate;
  final String? email;

  const SubscriptionStatus({
    required this.allowed,
    required this.message,
    this.expireDate,
    this.email,
  });
}

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  /// Set true while PlayerScreen is active so idle auto-logout never interrupts playback.
  static bool isVideoPlaying = false;

  static User? get currentUser => _auth.currentUser;

  static Future<void> saveCredentials(String email, String password) async {
    await _secureStorage.write(key: 'saved_email', value: email.trim());
    await _secureStorage.write(key: 'saved_password', value: password);
    await _secureStorage.write(key: 'remember_me', value: 'true');
  }

  static Future<void> clearCredentials() async {
    await _secureStorage.delete(key: 'saved_email');
    await _secureStorage.delete(key: 'saved_password');
    await _secureStorage.write(key: 'remember_me', value: 'false');
  }

  static Future<({String email, String password, bool remember})>
      loadSavedCredentials() async {
    final remember = (await _secureStorage.read(key: 'remember_me')) != 'false';
    if (!remember) {
      return (email: '', password: '', remember: false);
    }
    final email = await _secureStorage.read(key: 'saved_email') ?? '';
    final password = await _secureStorage.read(key: 'saved_password') ?? '';
    return (email: email, password: password, remember: true);
  }

  static Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('app_device_id');
    if (id == null || id.isEmpty) {
      final rand = Random.secure();
      final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
      id = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString('app_device_id', id);
    }
    return id;
  }

  static Future<void> signUp(String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = cred.user!.uid;
    final deviceId = await getOrCreateDeviceId();

    await _db.collection('users').doc(uid).set({
      'email': email.trim(),
      'is_active': false,
      'expire_date': '',
      'device_id': deviceId,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> sendPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  static Future<void> signOut() async {
    await _auth.signOut();
  }

  /// Verifies active subscription, expiry date (YYYY-MM-DD), and 1-device lock.
  static Future<SubscriptionStatus> verifySubscription() async {
    final user = _auth.currentUser;
    if (user == null) {
      return const SubscriptionStatus(
        allowed: false,
        message: 'Please sign in to continue.',
      );
    }

    final deviceId = await getOrCreateDeviceId();
    final docRef = _db.collection('users').doc(user.uid);
    final snap = await docRef.get();

    if (!snap.exists) {
      await docRef.set({
        'email': user.email ?? '',
        'is_active': false,
        'expire_date': '',
        'device_id': deviceId,
        'created_at': FieldValue.serverTimestamp(),
      });
      return SubscriptionStatus(
        allowed: false,
        email: user.email,
        message:
            'Your account is pending activation. Please contact admin to activate your subscription.',
      );
    }

    final data = snap.data() ?? {};
    final isActive = data['is_active'] == true;
    final expireStr = (data['expire_date'] as String? ?? '').trim();
    final savedDeviceId = (data['device_id'] as String? ?? '').trim();

    if (!isActive) {
      return SubscriptionStatus(
        allowed: false,
        email: user.email,
        expireDate: expireStr.isEmpty ? null : expireStr,
        message:
            'Your subscription is not active. Please contact admin to activate your account.',
      );
    }

    if (expireStr.isNotEmpty) {
      final exp = DateTime.tryParse(expireStr);
      if (exp != null) {
        final endOfDay = DateTime(exp.year, exp.month, exp.day, 23, 59, 59);
        if (DateTime.now().isAfter(endOfDay)) {
          return SubscriptionStatus(
            allowed: false,
            email: user.email,
            expireDate: expireStr,
            message:
                'Your subscription expired on $expireStr. Please renew to continue.',
          );
        }
      }
    }

    // 1-Device Lock: if admin cleared device_id, bind this device.
    if (savedDeviceId.isEmpty) {
      await docRef.update({'device_id': deviceId});
    } else if (savedDeviceId != deviceId) {
      return SubscriptionStatus(
        allowed: false,
        email: user.email,
        expireDate: expireStr.isEmpty ? null : expireStr,
        message:
            'This account is already registered on another device. Contact admin to reset your device lock.',
      );
    }

    return SubscriptionStatus(
      allowed: true,
      email: user.email,
      expireDate: expireStr.isEmpty ? null : expireStr,
      message: 'Active',
    );
  }
}
