import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/firebase_auth_service.dart';
import '../widgets/email_login_form.dart';
import '../widgets/phone_login_form.dart';
import '../widgets/google_signin_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<FirebaseAuthService>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Firebase Auth'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Email', icon: Icon(Icons.email)),
            Tab(text: 'Phone', icon: Icon(Icons.phone)),
            Tab(text: 'Google', icon: Icon(Icons.login)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          EmailLoginForm(authService: authService),
          PhoneLoginForm(authService: authService),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.circle_outlined, size: 64, color: Colors.blue),
                const SizedBox(height: 24),
                const Text(
                  'Quick & Easy Login',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sign in with your Google account',
                  style: TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),
                GoogleSignInButton(authService: authService),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
