import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Yeni kullanıcı kaydı
  Future<UserCredential> register({
    required String email,
    required String password,
  }) async {
    return await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Kullanıcı girişi
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Kullanıcı çıkışı
  // Kullanıcı çıkışı
  Future<void> logout() async {
    await _auth.signOut();
  }

  // Kullanıcının mevcut şifresini değiştir.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;

    if (user == null || user.email == null) {
      throw StateError('Aktif kullanıcı bulunamadı.');
    }

    if (newPassword.length < 6) {
      throw ArgumentError('Yeni şifre en az 6 karakter olmalıdır.');
    }

    if (currentPassword == newPassword) {
      throw ArgumentError('Yeni şifre mevcut şifreden farklı olmalıdır.');
    }

    // Mevcut şifre ile kullanıcı kimliğini doğrula.
    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword,
    );

    await user.reauthenticateWithCredential(credential);

    // Yeni şifreyi Firebase Authentication'a kaydet.
    await user.updatePassword(newPassword);
  }

  // YENİ: Şifre sıfırlama işlemi
  Future<void> resetPassword({required String email}) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  // Kullanıcının oturum durumunu dinleme
  Stream<User?> get authStateChanges {
    return _auth.authStateChanges();
  }
}
