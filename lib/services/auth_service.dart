import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PasswordValidator {
  static const int minLength = 8;

  static List<PasswordRule> getRules(String password) {
    return [
      PasswordRule(
        label: 'At least 8 characters',
        passed: password.length >= 8,
      ),
      PasswordRule(
        label: 'One uppercase letter (A-Z)',
        passed: password.contains(RegExp(r'[A-Z]')),
      ),
      PasswordRule(
        label: 'One lowercase letter (a-z)',
        passed: password.contains(RegExp(r'[a-z]')),
      ),
      PasswordRule(
        label: 'One number (0-9)',
        passed: password.contains(RegExp(r'[0-9]')),
      ),
      PasswordRule(
        label: 'One special character (!@#\$%^&*)',
        passed: password.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]')),
      ),
    ];
  }

  static bool isValid(String password) {
    return getRules(password).every((rule) => rule.passed);
  }

  static String? validate(String password) {
    final rules = getRules(password);
    final failed = rules.where((r) => !r.passed).toList();
    if (failed.isEmpty) return null;
    return 'Password must have: ${failed.map((r) => r.label).join(', ')}';
  }
}

class PasswordRule {
  final String label;
  final bool passed;
  const PasswordRule({required this.label, required this.passed});
}

class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStream => _auth.authStateChanges();

  Future<void> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required DateTime dob,
  }) async {
    // Validate password rules before sending to Firebase
    final passwordError = PasswordValidator.validate(password);
    if (passwordError != null) {
      throw Exception(passwordError);
    }

    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _db.collection('users').doc(cred.user!.uid).set({
      'firstName': firstName,
      'lastName': lastName,
      'dob': dob.toIso8601String(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> login(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> signOut() async => await _auth.signOut();
}
