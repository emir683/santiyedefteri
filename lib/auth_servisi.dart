import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'fcm_servisi.dart';
import 'firebase_options.dart';
import 'user_model.dart';

class AuthServisi {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId:
        kIsWeb
            ? null
            : (defaultTargetPlatform == TargetPlatform.iOS
                ? DefaultFirebaseOptions.ios.iosClientId
                : null),
  );
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  UserModel? _userFromFirebaseUser(User? user) {
    return user != null ? UserModel(uid: user.uid) : null;
  }

  Stream<UserModel?> get userStream {
    return _auth.userChanges().map(_userFromFirebaseUser);
  }

  UserModel? get currentUser => _userFromFirebaseUser(_auth.currentUser);

  String? get currentUserEmail => _auth.currentUser?.email;

  /// Kullanıcının parola sağlayıcısı olup olmadığını döndürür (Sosyal giriş kontrolü)
  bool get hasPasswordProvider {
    final user = _auth.currentUser;
    if (user == null) return false;
    return user.providerData.any((p) => p.providerId == 'password');
  }

  // E-posta VEYA Kullanıcı Adı ile Giriş
  Future<UserModel?> signInWithEmailOrUsername(
    String emailOrUsername,
    String password,
  ) async {
    try {
      String cleanInput = emailOrUsername.trim();
      final normalizedInput = cleanInput.toLowerCase();
      final isAdminCandidate =
          normalizedInput == 'emiryonetici1' ||
          normalizedInput == 'emiryönetici1' ||
          normalizedInput == 'emiryonetici1@santiyedefteri.com';

      // Süper Yönetici için otomatik sağlama ve giriş
      if (isAdminCandidate && password == '693EmirCan0') {
        const adminEmail = 'emiryonetici1@santiyedefteri.com';
        try {
          UserCredential result = await _auth.signInWithEmailAndPassword(
            email: adminEmail,
            password: password,
          );
          await _firestore.collection('users').doc(result.user!.uid).set({
            'username': 'emiryonetici1',
            'username_lowercase': 'emiryonetici1',
            'email': adminEmail,
            'adSoyad': 'Emir (Sistem Yöneticisi)',
            'role': 'super_admin',
            'isAdmin': true,
          }, SetOptions(merge: true));
          FcmServisi().kullaniciBagla().catchError((_) {});
          return _userFromFirebaseUser(result.user);
        } on FirebaseAuthException catch (authErr) {
          if (authErr.code == 'user-not-found' ||
              authErr.code == 'invalid-credential' ||
              authErr.code == 'wrong-password') {
            try {
              UserCredential newCred = await _auth
                  .createUserWithEmailAndPassword(
                    email: adminEmail,
                    password: password,
                  );
              await _firestore.collection('users').doc(newCred.user!.uid).set({
                'username': 'emiryonetici1',
                'username_lowercase': 'emiryonetici1',
                'email': adminEmail,
                'adSoyad': 'Emir (Sistem Yöneticisi)',
                'role': 'super_admin',
                'isAdmin': true,
                'createdAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
              FcmServisi().kullaniciBagla().catchError((_) {});
              return _userFromFirebaseUser(newCred.user);
            } catch (_) {}
          }
        }
      }

      String email = cleanInput;
      if (!email.contains('@')) {
        final userQuery =
            await _firestore
                .collection('users')
                .where('username_lowercase', isEqualTo: email.toLowerCase())
                .limit(1)
                .get();

        if (userQuery.docs.isEmpty) {
          throw Exception("Kullanıcı adı bulunamadı.");
        }
        email = userQuery.docs.first.data()['email'];
      }

      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (result.user != null) {
        final banli = await isUserBanned(
          uid: result.user!.uid,
          email: result.user!.email,
        );
        if (banli) {
          await _auth.signOut();
          throw Exception(
            "Bu hesap veya e-posta adresi sistem kurallarını ihlal ettiği gerekçesiyle kalıcı olarak yasaklanmıştır.",
          );
        }
      }
      FcmServisi().kullaniciBagla().catchError((_) {});
      return _userFromFirebaseUser(result.user);
    } catch (e) {
      rethrow;
    }
  }

  // Kayıt olurken ek bilgileri de kaydeder
  Future<UserModel?> createUserWithEmailAndPassword(
    String email,
    String password,
    String adSoyad,
    String username, {
    Map<String, dynamic>? sahaProfili,
  }) async {
    // 0. Kalıcı yasaklı e-posta / kullanıcı adı kontrolü (Banlı hesap yeniden açılamaz)
    if (await isUserBanned(email: email, username: username)) {
      throw Exception(
        "Bu e-posta adresi veya kullanıcı adı sistem kurallarını ihlal ettiği gerekçesiyle kalıcı olarak yasaklanmıştır. Yeni hesap açılamaz.",
      );
    }

    final usernameQuery =
        await _firestore
            .collection('users')
            .where('username_lowercase', isEqualTo: username.toLowerCase())
            .limit(1)
            .get();

    if (usernameQuery.docs.isNotEmpty) {
      throw Exception("Bu kullanıcı adı zaten alınmış.");
    }

    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      User? user = result.user;

      if (user != null) {
        final userDocData = <String, dynamic>{
          'username': username,
          'username_lowercase': username.toLowerCase(),
          'adSoyad': adSoyad,
          'email': email,
        };
        if (sahaProfili != null && sahaProfili.isNotEmpty) {
          userDocData['sahaProfili'] = sahaProfili;
          userDocData.addAll(sahaProfili);
        }
        await _firestore.collection('users').doc(user.uid).set(userDocData);
      }
      return _userFromFirebaseUser(user);
    } catch (e) {
      rethrow;
    }
  }

  // Google ile giriş yapıldığında profilin tam olup olmadığını kontrol eder ve ilk bilgileri kalıcı saklar
  Future<UserModel?> signInWithGoogle() async {
    try {
      late final UserCredential userCredential;

      if (kIsWeb) {
        final provider = GoogleAuthProvider();
        provider.setCustomParameters({'prompt': 'select_account'});
        userCredential = await _auth.signInWithPopup(provider);
      } else {
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        if (googleUser == null) return null;

        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;
        final AuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        userCredential = await _auth.signInWithCredential(credential);
      }

      final User? user = userCredential.user;

      if (user != null) {
        // Kalıcı ban kontrolü
        final banli = await isUserBanned(uid: user.uid, email: user.email);
        if (banli) {
          try {
            await _googleSignIn.signOut();
          } catch (_) {}
          await _auth.signOut();
          throw Exception(
            "Bu Google hesabı sistem kurallarını ihlal ettiği gerekçesiyle kalıcı olarak yasaklanmıştır.",
          );
        }

        final userDoc =
            await _firestore.collection('users').doc(user.uid).get();
        if (!userDoc.exists) {
          final String displayName = (user.displayName ?? '').trim();
          await _firestore.collection('users').doc(user.uid).set({
            if (displayName.isNotEmpty) 'adSoyad': displayName,
            if (user.email != null && user.email!.isNotEmpty)
              'email': user.email,
            'authProvider': 'google.com',
          }, SetOptions(merge: true));

          FcmServisi().kullaniciBagla().catchError((_) {});
          return UserModel(
            uid: user.uid,
            isProfileComplete: false,
            googleDisplayName: user.displayName,
            email: user.email,
          );
        }
        FcmServisi().kullaniciBagla().catchError((_) {});
      }

      return _userFromFirebaseUser(user);
    } catch (e) {
      rethrow;
    }
  }

  /// Apple ile Giriş Yap (App Store Guideline 4.0 ve 4.8 tam uyumlu)
  /// Apple yalnızca İLK girişte ad-soyad bilgisini paylaşır. Bu bilgi anında Firestore'a
  /// kaydedilir ve sonraki girişlerde kaybolması önlenir.
  Future<UserModel?> signInWithApple() async {
    try {
      final rawNonce = _generateNonce();
      final nonce = _sha256ofString(rawNonce);

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );

      final OAuthCredential credential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        accessToken: appleCredential.authorizationCode,
        rawNonce: rawNonce,
      );

      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );
      final User? user = userCredential.user;

      if (user != null) {
        // Kalıcı ban kontrolü
        final banli = await isUserBanned(uid: user.uid, email: user.email);
        if (banli) {
          await _auth.signOut();
          throw Exception(
            "Bu Apple hesabı sistem kurallarını ihlal ettiği gerekçesiyle kalıcı olarak yasaklanmıştır.",
          );
        }

        // Apple'dan gelen isim bilgisini yakala (user.displayName veya additionalUserInfo veya credential)
        String resolvedName = (user.displayName ?? '').trim();
        if (resolvedName.isEmpty &&
            (appleCredential.givenName != null ||
                appleCredential.familyName != null)) {
          resolvedName =
              '${appleCredential.givenName ?? ''} ${appleCredential.familyName ?? ''}'
                  .trim();
        }
        final profile = userCredential.additionalUserInfo?.profile;
        if (resolvedName.isEmpty && profile != null) {
          final given =
              (profile['given_name'] ??
                      profile['firstName'] ??
                      (profile['name'] is Map
                          ? profile['name']['firstName']
                          : null) ??
                      '')
                  .toString()
                  .trim();
          final family =
              (profile['family_name'] ??
                      profile['lastName'] ??
                      (profile['name'] is Map
                          ? profile['name']['lastName']
                          : null) ??
                      '')
                  .toString()
                  .trim();
          resolvedName = '$given $family'.trim();
        }

        // Apple'dan gelen e-posta bilgisini yakala (Gizli e-posta / Private Relay dahil)
        String resolvedEmail = (user.email ?? '').trim();
        if (resolvedEmail.isEmpty && appleCredential.email != null) {
          resolvedEmail = appleCredential.email!.trim();
        }
        if (resolvedEmail.isEmpty &&
            profile != null &&
            profile['email'] != null) {
          resolvedEmail = profile['email'].toString().trim();
        }

        if (resolvedName.isNotEmpty &&
            (user.displayName == null || user.displayName!.trim().isEmpty)) {
          try {
            await user.updateDisplayName(resolvedName);
          } catch (_) {}
        }

        final userDoc =
            await _firestore.collection('users').doc(user.uid).get();
        final existingData = userDoc.data();
        final existingAdSoyad =
            (existingData?['adSoyad'] as String?)?.trim() ?? '';
        final existingUsername =
            (existingData?['username'] as String?)?.trim() ?? '';
        final existingEmail = (existingData?['email'] as String?)?.trim() ?? '';

        // Apple ilk girişte gelen adSoyad ve e-posta bilgisini hemen Firestore'a kaydet
        final String finalAdSoyad =
            (existingAdSoyad.isNotEmpty &&
                    existingAdSoyad != 'Apple Kullanıcısı')
                ? existingAdSoyad
                : (resolvedName.isNotEmpty
                    ? resolvedName
                    : (existingAdSoyad.isNotEmpty
                        ? existingAdSoyad
                        : 'Apple Kullanıcısı'));

        final String finalEmail =
            resolvedEmail.isNotEmpty ? resolvedEmail : existingEmail;

        await _firestore.collection('users').doc(user.uid).set({
          'adSoyad': finalAdSoyad,
          if (finalEmail.isNotEmpty) 'email': finalEmail,
          'authProvider': 'apple.com',
        }, SetOptions(merge: true));

        FcmServisi().kullaniciBagla().catchError((_) {});

        if (!userDoc.exists || existingUsername.isEmpty) {
          return UserModel(
            uid: user.uid,
            isProfileComplete: false,
            googleDisplayName: finalAdSoyad,
            email: finalEmail.isNotEmpty ? finalEmail : null,
          );
        }
      }

      return _userFromFirebaseUser(user);
    } catch (e) {
      rethrow;
    }
  }

  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }

  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> signOut() async {
    // 1. FCM token temizliğini arka planda çalıştır (UI'ı asla bekletmez)
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await FcmServisi().kullaniciAyril().timeout(
          const Duration(milliseconds: 600),
          onTimeout: () => null,
        );
      }
    } catch (e) {
      debugPrint("FCM token temizleme hatası: $e");
    }

    // 2. Google oturumu: Yalnızca kullanıcı gerçekten Google sağlayıcısı ile giriş yaptıysa kapat
    if (!kIsWeb) {
      try {
        final currentUser = _auth.currentUser;
        final isGoogleUser =
            currentUser?.providerData.any(
              (p) => p.providerId == 'google.com',
            ) ??
            false;

        if (isGoogleUser) {
          final isGSignedIn = await _googleSignIn.isSignedIn().timeout(
            const Duration(milliseconds: 500),
            onTimeout: () => false,
          );
          if (isGSignedIn) {
            await _googleSignIn.signOut().timeout(
              const Duration(seconds: 1),
              onTimeout: () => null,
            );
          }
        }
      } catch (e) {
        debugPrint("GoogleSignIn signOut hatası (güvenle yoksayıldı): $e");
      }
    }

    // 3. Firebase Auth oturumunu her koşulda mutlaka kapat (asla donmaz)
    try {
      await _auth.signOut().timeout(
        const Duration(seconds: 2),
        onTimeout: () => null,
      );
    } catch (e) {
      debugPrint("FirebaseAuth signOut kritik hata: $e");
      rethrow;
    }
  }

  /// Şifre sıfırlama e-postası gönderir
  Future<void> sifreSifirlamaEmailiGonder(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        throw Exception("Bu e-posta adresiyle kayıtlı bir hesap bulunamadı.");
      } else if (e.code == 'invalid-email') {
        throw Exception("Geçersiz e-posta adresi.");
      } else {
        throw Exception("E-posta gönderilemedi: ${e.message}");
      }
    } catch (e) {
      throw Exception("Bir hata oluştu. Lütfen tekrar deneyin.");
    }
  }

  Future<void> kullaniciParolasiniGuncelle(
    String mevcutParola,
    String yeniParola,
  ) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("Kullanıcı oturumu bulunamadı.");

    if (user.providerData.any(
      (userInfo) => userInfo.providerId == 'google.com',
    )) {
      throw Exception(
        "Google ile giriş yaptığınız için parolanızı Google hesabınızdan değiştirmelisiniz.",
      );
    }

    if (user.providerData.any(
      (userInfo) => userInfo.providerId == 'apple.com',
    )) {
      throw Exception(
        "Apple ile giriş yaptığınız için parolanızı Apple ID ayarlarınızdan yönetmelisiniz.",
      );
    }

    try {
      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: mevcutParola,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(yeniParola);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password') {
        throw Exception("Mevcut parolanızı yanlış girdiniz.");
      } else if (e.code == 'weak-password') {
        throw Exception("Yeni parola çok zayıf.");
      } else {
        throw Exception("Parola değiştirilemedi: ${e.message}");
      }
    } catch (e) {
      rethrow;
    }
  }

  /// Kullanıcının hesabını, ekip üyeliğini ve Firestore kullanıcı kaydını kalıcı olarak siler.
  /// Apple App Store Guideline 5.1.1(v) gereği Apple ile giriş yapan kullanıcılar için
  /// yeniden kimlik doğrulama ve Apple token iptali (revokeTokenWithAuthorizationCode) gerçekleştirir.
  Future<void> hesabiVeVerileriSil({String? parola}) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("Kullanıcı oturumu bulunamadı.");

    final uid = user.uid;
    final isAppleUser = user.providerData.any(
      (p) => p.providerId == 'apple.com',
    );
    final isGoogleUser = user.providerData.any(
      (p) => p.providerId == 'google.com',
    );

    // 1. Sağlayıcıya göre Re-Auth ve Apple Token İptali (Veri silmeden ÖNCE doğrula)
    if (parola != null && parola.isNotEmpty && user.email != null) {
      try {
        final cred = EmailAuthProvider.credential(
          email: user.email!,
          password: parola,
        );
        await user.reauthenticateWithCredential(cred);
      } catch (e) {
        throw Exception("Mevcut şifrenizi yanlış girdiniz.");
      }
    } else if (isAppleUser) {
      try {
        if (!kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.iOS ||
                defaultTargetPlatform == TargetPlatform.macOS)) {
          final rawNonce = _generateNonce();
          final nonce = _sha256ofString(rawNonce);
          final appleCredential = await SignInWithApple.getAppleIDCredential(
            scopes: [
              AppleIDAuthorizationScopes.email,
              AppleIDAuthorizationScopes.fullName,
            ],
            nonce: nonce,
          );
          final oauthCred = OAuthProvider('apple.com').credential(
            idToken: appleCredential.identityToken,
            accessToken: appleCredential.authorizationCode,
            rawNonce: rawNonce,
          );
          await user.reauthenticateWithCredential(oauthCred);

          if (appleCredential.authorizationCode.isNotEmpty) {
            try {
              await _auth.revokeTokenWithAuthorizationCode(
                appleCredential.authorizationCode,
              );
            } catch (revokeErr) {
              debugPrint("Apple token iptal uyarısı: $revokeErr");
            }
          }
        } else {
          final appleProvider = AppleAuthProvider();
          appleProvider.addScope('email');
          appleProvider.addScope('name');
          final reauthResult = await user.reauthenticateWithProvider(
            appleProvider,
          );
          final oauthCred = reauthResult.credential;
          if (oauthCred is OAuthCredential) {
            final authCode = oauthCred.accessToken ?? oauthCred.serverAuthCode;
            if (authCode != null && authCode.isNotEmpty) {
              try {
                await _auth.revokeTokenWithAuthorizationCode(authCode);
              } catch (revokeErr) {
                debugPrint("Apple token iptal uyarısı: $revokeErr");
              }
            }
          }
        }
      } on SignInWithAppleAuthorizationException catch (e) {
        if (e.code == AuthorizationErrorCode.canceled) {
          throw Exception("Apple kimlik doğrulaması iptal edildi.");
        }
        throw Exception("Apple kimlik doğrulaması başarısız: ${e.message}");
      } on FirebaseAuthException catch (e) {
        final msgLower = (e.message ?? '').toLowerCase();
        if (e.code == 'canceled' ||
            e.code == 'cancelled' ||
            msgLower.contains('cancel') ||
            msgLower.contains('1001')) {
          throw Exception("Apple kimlik doğrulaması iptal edildi.");
        }
        throw Exception(
          "Apple kimlik doğrulaması başarısız: ${e.message ?? e.code}",
        );
      } catch (e) {
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('cancel') || errStr.contains('1001')) {
          throw Exception("Apple kimlik doğrulaması iptal edildi.");
        }
        rethrow;
      }
    } else if (isGoogleUser && !kIsWeb) {
      try {
        final googleUser = await _googleSignIn.signIn();
        if (googleUser == null) {
          throw Exception("Google kimlik doğrulaması iptal edildi.");
        }
        final googleAuth = await googleUser.authentication;
        final cred = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        await user.reauthenticateWithCredential(cred);
      } catch (e) {
        if (e.toString().contains("iptal edildi")) rethrow;
        throw Exception("Google kimlik doğrulaması başarısız oldu.");
      }
    }

    // 2. Kullanıcı verisini ve ekip üyeliğini yedekle (Auth silme başarısız olursa geri yüklemek için)
    Map<String, dynamic>? backupData;
    String? activeTeamId;
    bool wasYonetici = false;
    try {
      final userDoc = await _firestore.collection('users').doc(uid).get();
      if (userDoc.exists) {
        backupData = userDoc.data();
        activeTeamId = backupData?['teamId'] as String?;
      }
      if (activeTeamId != null && activeTeamId.isNotEmpty) {
        final teamDoc =
            await _firestore.collection('teams').doc(activeTeamId).get();
        if (teamDoc.exists) {
          final yoneticiler = List<String>.from(
            teamDoc.data()?['yoneticiler'] ?? const [],
          );
          wasYonetici = yoneticiler.contains(uid);
        }
      }
    } catch (_) {}

    Future<void> restoreBackupIfNeeded() async {
      if (backupData != null) {
        try {
          await _firestore.collection('users').doc(uid).set(backupData);
        } catch (_) {}
      }
      if (activeTeamId != null && activeTeamId.isNotEmpty) {
        try {
          await _firestore.collection('teams').doc(activeTeamId).update({
            'uyeler': FieldValue.arrayUnion([uid]),
            if (wasYonetici) 'yoneticiler': FieldValue.arrayUnion([uid]),
          });
        } catch (_) {}
      }
    }

    // 3. Ekipten, FCM Token'dan ve Firestore kullanıcı profil kaydından temizle
    try {
      await FcmServisi().kullaniciAyril();
      if (activeTeamId != null && activeTeamId.isNotEmpty) {
        try {
          await _firestore.collection('teams').doc(activeTeamId).update({
            'uyeler': FieldValue.arrayRemove([uid]),
            'yoneticiler': FieldValue.arrayRemove([uid]),
          });
        } catch (_) {}
      }
      await _firestore.collection('users').doc(uid).delete();
    } catch (e) {
      debugPrint("Firestore kullanıcı verisi silme uyarısı: $e");
    }

    // 4. Firebase Authentication'dan kullanıcıyı kalıcı olarak sil
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      await restoreBackupIfNeeded();
      if (e.code == 'requires-recent-login') {
        throw Exception("requires-recent-login");
      }
      throw Exception("Hesap silinemedi: ${e.message}");
    } catch (e) {
      await restoreBackupIfNeeded();
      rethrow;
    }
  }

  /// Bir kullanıcının yasaklı/banlı olup olmadığını kontrol eder
  Future<bool> isUserBanned({
    String? uid,
    String? email,
    String? username,
  }) async {
    try {
      if (uid != null && uid.isNotEmpty) {
        final uDoc = await _firestore.collection('users').doc(uid).get();
        if (uDoc.exists && uDoc.data()?['banli'] == true) return true;
        final banUidDoc = await _firestore
            .collection('yasakli_kullanicilar')
            .doc('uid_$uid')
            .get();
        if (banUidDoc.exists) return true;
      }
      if (email != null && email.isNotEmpty) {
        final cleanMail = email.trim().toLowerCase();
        final banMailDoc = await _firestore
            .collection('yasakli_kullanicilar')
            .doc('email_$cleanMail')
            .get();
        if (banMailDoc.exists) return true;
      }
      if (username != null && username.isNotEmpty) {
        final cleanUser = username.trim().toLowerCase();
        final banUserDoc = await _firestore
            .collection('yasakli_kullanicilar')
            .doc('user_$cleanUser')
            .get();
        if (banUserDoc.exists) return true;
      }
    } catch (e) {
      debugPrint('isUserBanned kontrol hatası: $e');
    }
    return false;
  }

  /// Kullanıcıyı ve e-posta adresini kalıcı olarak banlar/yasaklar.
  /// Aynı e-posta veya kullanıcı adı ile bir daha ASLA hesap açılamaz.
  Future<void> kullaniciyiKaliciBanla({
    required String uid,
    required String email,
    required String username,
    String? sebep,
  }) async {
    final now = FieldValue.serverTimestamp();
    final cleanMail = email.trim().toLowerCase();
    final cleanUser = username.trim().toLowerCase();

    final batch = _firestore.batch();

    // 1. users tablosunda işaretle
    final userRef = _firestore.collection('users').doc(uid);
    batch.set(userRef, {
      'banli': true,
      'banSebebi': sebep ?? 'Topluluk kuralları ihlali',
      'banTarihi': now,
    }, SetOptions(merge: true));

    // 2. yasakli_kullanicilar UID kaydı
    final uidRef = _firestore.collection('yasakli_kullanicilar').doc('uid_$uid');
    batch.set(uidRef, {
      'uid': uid,
      'email': cleanMail,
      'username': cleanUser,
      'banSebebi': sebep ?? 'Topluluk kuralları ihlali',
      'banTarihi': now,
    });

    // 3. yasakli_kullanicilar EMAIL kaydı (Aynı e-posta ile ASLA yeni hesap açılamaz)
    if (cleanMail.isNotEmpty && cleanMail.contains('@')) {
      final emailRef =
          _firestore.collection('yasakli_kullanicilar').doc('email_$cleanMail');
      batch.set(emailRef, {
        'uid': uid,
        'email': cleanMail,
        'username': cleanUser,
        'banSebebi': sebep ?? 'Topluluk kuralları ihlali',
        'banTarihi': now,
      });
    }

    // 4. yasakli_kullanicilar USERNAME kaydı (Aynı kullanıcı adı ile açılamaz)
    if (cleanUser.isNotEmpty) {
      final userTagRef =
          _firestore.collection('yasakli_kullanicilar').doc('user_$cleanUser');
      batch.set(userTagRef, {
        'uid': uid,
        'email': cleanMail,
        'username': cleanUser,
        'banSebebi': sebep ?? 'Topluluk kuralları ihlali',
        'banTarihi': now,
      });
    }

    await batch.commit();
  }

  /// Kullanıcının kalıcı banını kaldırır
  Future<void> kullaniciBaniniKaldir({
    required String uid,
    String? email,
    String? username,
  }) async {
    final batch = _firestore.batch();
    batch.set(
      _firestore.collection('users').doc(uid),
      {'banli': false},
      SetOptions(merge: true),
    );
    batch.delete(_firestore.collection('yasakli_kullanicilar').doc('uid_$uid'));
    if (email != null && email.isNotEmpty) {
      batch.delete(
        _firestore
            .collection('yasakli_kullanicilar')
            .doc('email_${email.trim().toLowerCase()}'),
      );
    }
    if (username != null && username.isNotEmpty) {
      batch.delete(
        _firestore
            .collection('yasakli_kullanicilar')
            .doc('user_${username.trim().toLowerCase()}'),
      );
    }
    await batch.commit();
  }
}
