import 'package:flutter/material.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ログイン')),
      body: Padding(
        padding: const EdgeInsets.all(20.0), // Adds space around the form
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center, // Centers the form vertically
          children: [
            // Email Text Field
            TextField(
              decoration: const InputDecoration(labelText: 'メールアドレス'),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 20), // Space between the fields
            // Password Text Field
            TextField(
              decoration: const InputDecoration(labelText: 'パスワード'),
              obscureText: true, // Hides the password text
            ),
            const SizedBox(height: 30), // Space before the button
            // Login Button
            ElevatedButton(
              onPressed: () {
                // We'll add the login logic here in the next step
              },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(
                  double.infinity,
                  50,
                ), // Makes the button wide
              ),
              child: const Text('ログイン'),
            ),
          ],
        ),
      ),
    );
  }
}
