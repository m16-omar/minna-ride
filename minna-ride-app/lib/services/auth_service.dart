import 'dart:async';

// Firebase is switched off for now (see pubspec.yaml).
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:firebase_core/firebase_core.dart';

import '../config/app_config.dart';
import '../models/user.dart';
import 'api_client.dart';

enum OtpChannel { firebase, api, offline }

class OtpChallenge {
  OtpChallenge(this.phone, this.channel, {this.verificationId, this.demoCode});
  final String phone;
  final OtpChannel channel;
  final String? verificationId;
  final String? demoCode;
}

class LoginResult {
  LoginResult(this.user, this.token, this.isNew);
  final AppUser user;
  final String? token; // null in offline demo mode
  final bool isNew;
}

/// Phone + OTP sign-in. Uses Firebase phone auth when the app has a Firebase
/// config, the API's OTP endpoints when the backend is reachable, and a local
/// demo code otherwise, so the login screens always work.
class AuthService {
  AuthService(this.api);

  final ApiClient api;
  bool firebaseReady = false;

  Future<void> init() async {
    // Firebase is switched off for now: login uses the API's OTP endpoints,
    // or the offline demo code when the API is unreachable.
    // try {
    //   await Firebase.initializeApp();
    //   firebaseReady = true;
    // } catch (_) {
    //   firebaseReady = false; // No google-services.json: demo OTP mode.
    // }
    firebaseReady = false;
  }

  /// Turns 0803..., 803... or +234803... into +234803...; null if invalid.
  static String? normalizePhone(String raw) {
    var d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('234')) d = d.substring(3);
    d = d.replaceFirst(RegExp(r'^0+'), '');
    return d.length == 10 ? '+234$d' : null;
  }

  Future<OtpChallenge> sendCode(String phone, {required bool backendOnline}) async {
    // if (firebaseReady) {
    //   final completer = Completer<OtpChallenge>();
    //   await FirebaseAuth.instance.verifyPhoneNumber(
    //     phoneNumber: phone,
    //     timeout: const Duration(seconds: 60),
    //     verificationCompleted: (_) {},
    //     verificationFailed: (e) {
    //       if (!completer.isCompleted) completer.completeError(ApiException(e.message ?? 'Could not send code'));
    //     },
    //     codeSent: (id, _) {
    //       if (!completer.isCompleted) completer.complete(OtpChallenge(phone, OtpChannel.firebase, verificationId: id));
    //     },
    //     codeAutoRetrievalTimeout: (_) {},
    //   );
    //   return completer.future;
    // }

    if (backendOnline) {
      final res = await api.post('auth/otp/request/', {'phone': phone});
      return OtpChallenge(res['phone'] ?? phone, OtpChannel.api, demoCode: res['demo_code']);
    }
    await Future.delayed(const Duration(milliseconds: 700));
    return OtpChallenge(phone, OtpChannel.offline, demoCode: AppConfig.demoOtp);
  }

  Future<LoginResult> verify(OtpChallenge c, String code, {String name = '', String email = ''}) async {
    switch (c.channel) {
      case OtpChannel.firebase:
        // Firebase is switched off for now; this path is never taken.
        throw ApiException('Firebase login is not enabled in this build.');
      //   final cred = PhoneAuthProvider.credential(verificationId: c.verificationId!, smsCode: code);
      //   final signed = await FirebaseAuth.instance.signInWithCredential(cred);
      //   final idToken = await signed.user?.getIdToken();
      //   try {
      //     final res = await api.post('auth/firebase/', {'id_token': idToken, 'name': name, 'email': email});
      //     return LoginResult(AppUser.fromJson(res['user']), res['token'], res['is_new'] == true);
      //   } catch (_) {
      //     // Backend down or not configured for Firebase: continue offline.
      //     return LoginResult(AppUser(phone: c.phone, name: name, email: email), null, true);
      //   }
      case OtpChannel.api:
        final res = await api.post('auth/otp/verify/', {'phone': c.phone, 'code': code, 'name': name, 'email': email});
        return LoginResult(AppUser.fromJson(res['user']), res['token'], res['is_new'] == true);
      case OtpChannel.offline:
        await Future.delayed(const Duration(milliseconds: 500));
        if (code != AppConfig.demoOtp) throw ApiException('Wrong code. In demo mode use ${AppConfig.demoOtp}.');
        return LoginResult(AppUser(phone: c.phone, name: name, email: email), null, true);
    }
  }

  Future<void> signOut() async {
    // if (firebaseReady) await FirebaseAuth.instance.signOut();
  }
}
