import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Stream of auth changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Sign Up
  Future<UserCredential> signUp(String email, String password) async {
    try {
      return await _auth.createUserWithEmailAndPassword(
          email: email, password: password);
    } catch (e) {
      rethrow;
    }
  }

  // Sign In
  Future<UserCredential> signIn(String email, String password) async {
    try {
      return await _auth.signInWithEmailAndPassword(
          email: email, password: password);
    } catch (e) {
      rethrow;
    }
  }

  // Sign Out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> updateDisplayName(String name) async {
    await _auth.currentUser?.updateDisplayName(name);
  }

  // Create Employee Account (secondary app)
  Future<UserCredential> createEmployeeAccount(String email, String password) async {
    FirebaseApp? tempApp;
    try {
      // Initialize a secondary app instance
      tempApp = await Firebase.initializeApp(
        name: 'tempAuthApp',
        options: Firebase.app().options,
      );

      // Create user using the secondary app's auth instance
      UserCredential credential = await FirebaseAuth.instanceFor(app: tempApp)
          .createUserWithEmailAndPassword(email: email, password: password);

      return credential;
    } catch (e) {
      rethrow;
    } finally {
      // Clean up the secondary app
      await tempApp?.delete();
    }
  }
}
