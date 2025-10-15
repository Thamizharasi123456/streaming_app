import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'dart:convert'; // for jsonEncode and jsonDecode
import 'package:http/http.dart' as http; // for HTTP requests

import 'firebase_options.dart';

import 'package:better_player/better_player.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:ui';
import 'dart:io';

const Color kPrimaryColor = Color(0xFF673AB7);
const Color kAccentColor = Color(0xFF42A5F5);
const Color kBackgroundColor = Color(0xFFF0F2F5); // Light Gray/White Background
const Color kCardColor = Colors.white; // White for cards/containers
const Color kTextColor = Colors.black87; // Dark text for light background

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class VideoPlaybackManager {
  static final Map<String, Duration> _playbackPositions = {};

  static Duration getPosition(String videoUrl) {
    return _playbackPositions[videoUrl] ?? Duration.zero;
  }

  static void savePosition(String videoUrl, Duration position) {
    if (position > Duration.zero) {
      _playbackPositions[videoUrl] = position;
    }
  }

  static void clearPosition(String videoUrl) {
    _playbackPositions.remove(videoUrl);
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData baseTheme = ThemeData.light(useMaterial3: true);

    return MaterialApp(
      title: 'Streamer App - Wavy Theme',
      theme: ThemeData(
        brightness: Brightness.light,
        primaryColor: kPrimaryColor,
        scaffoldBackgroundColor: kBackgroundColor,

        colorScheme: ColorScheme.light(
          primary: kPrimaryColor,
          secondary: kAccentColor,
          background: kBackgroundColor,
          surface: kCardColor,
        ),

        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          titleTextStyle: TextStyle(
            color: kTextColor,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          iconTheme: const IconThemeData(color: kTextColor),
        ),

        cardTheme: CardThemeData(
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          color: kCardColor,
          surfaceTintColor: Colors.transparent,
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            foregroundColor: kCardColor,
            backgroundColor: kPrimaryColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(vertical: 18),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: kAccentColor, width: 2),
          ),
          filled: true,
          fillColor: kCardColor,
          labelStyle: TextStyle(color: kTextColor.withOpacity(0.7)),
          hintStyle: TextStyle(color: kTextColor.withOpacity(0.5)),
        ),
        textTheme: baseTheme.textTheme.apply(
          bodyColor: kTextColor,
          displayColor: kTextColor,
        ),
        useMaterial3: true,
      ),
      debugShowCheckedModeBanner: false,
      home: const AuthWrapper(),
    );
  }
}

class WavyHeader extends StatelessWidget {
  const WavyHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 250,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [kAccentColor, kPrimaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(50),
          bottomRight: Radius.circular(50),
        ),
      ),
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.ondemand_video, size: 60, color: Colors.white),
            SizedBox(height: 10),
            Text(
              'YOUTUBE',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

Future<void> _logout(BuildContext context) async {
  // Show confirmation
  final confirm = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: kCardColor,
      title: const Text("Logout", style: TextStyle(color: kTextColor)),
      content: const Text("Are you sure you want to logout?", style: TextStyle(color: kTextColor)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text("Cancel", style: TextStyle(color: kAccentColor)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text("Logout", style: TextStyle(color: kPrimaryColor)),
        ),
      ],
    ),
  );

  if (confirm != true) return;

  try {
    // Sign out
    await FirebaseAuth.instance.signOut();

    // Close the drawer if it is still open
    // Use root navigator so that we close the drawer (if present) or any route above.
    // The drawer is a route on top of the Scaffold, so pop once if possible.
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(); // closes dialog if still present OR closes drawer if open
    }

    // OPTIONAL: show a quick success message
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Logged out successfully')),
    );

    // Navigate to login/auth wrapper and remove previous routes
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const AuthWrapper()), // or LoginPage()
      (route) => false,
    );
  } catch (e) {
    // If signOut failed, notify the user
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Logout failed: $e')),
    );
  }
}




  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    return ListTile(
      leading: Icon(icon, color: iconColor ?? kPrimaryColor),
      title: Text(title, style: const TextStyle(fontSize: 16)),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: kCardColor,
      child: Column(
        children: [
          DrawerHeader(
            margin: EdgeInsets.zero,
            padding: EdgeInsets.zero,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [kPrimaryColor, kAccentColor],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(20),
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Icon(Icons.person_pin, size: 40, color: Colors.white),
                  const SizedBox(height: 8),
                  Text(
                    FirebaseAuth.instance.currentUser?.email ?? 'User Menu',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),

          _buildDrawerItem(
            icon: Icons.home,
            title: 'Home (Categories)',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const CategoriesSelectionPage()),
                      (route) => false
              );
            },
          ),
          const Divider(),
          _buildDrawerItem(
            icon: Icons.settings,
            title: 'Settings',
            onTap: () {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Settings page not yet implemented.')),
              );
            },
          ),

          const Expanded(child: SizedBox()),
          const Divider(),
          // inside AppDrawer build()
_buildDrawerItem(
  icon: Icons.logout,
  title: 'Logout',
  iconColor: Colors.redAccent,
  onTap: () {
    _logout(context); // do NOT pop here — let _logout handle closing.
  },
),

          const SizedBox(height: 10),
        ],
      ),
    );
  }
}


class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: kAccentColor)),
          );
        }
        if (snapshot.hasData) {
          return const CategoriesSelectionPage();
        }
        return const LoginPage();
      },
    );
  }
}


/* -------------------------
   LOGIN PAGE
------------------------- */


class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final email = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter email & password")),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final response = await http.post(
        Uri.parse('http://127.0.0.1:6000/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        // Login successful
        final userId = data['user_id'].toString();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_id', userId);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? "Login successful")),
        );

        // Navigate to Categories page
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const CategoriesSelectionPage(),
          ),
        );
      } else {
        // Login failed
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? "Invalid credentials")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Login", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      extendBodyBehindAppBar: true,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const WavyHeader(),
            Padding(
              padding: const EdgeInsets.all(30.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Welcome back!',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 28,
                      color: kTextColor,
                    ),
                  ),
                  const SizedBox(height: 30),
                  TextField(
                    controller: _usernameController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined, color: kAccentColor),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _passwordController,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      prefixIcon: Icon(Icons.lock_outline, color: kAccentColor),
                    ),
                    obscureText: true,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const ForgotPasswordPage(),
                            ),
                          );
                        },
                        child: Text('Forgot password?', style: TextStyle(color: kPrimaryColor)),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const SignUpPage(),
                            ),
                          );
                        },
                        child: Text('Sign Up!', style: TextStyle(color: kPrimaryColor)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 58,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _login,
                      child: _loading
                          ? const CircularProgressIndicator(color: kCardColor)
                          : const Text('Login'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ----------------------------------------------------------------------------------
// NEW REGISTRATION (SIGN UP) PAGE
// ----------------------------------------------------------------------------------
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _phoneController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    String email = _emailController.text.trim();
    String password = _passwordController.text.trim();
    String username = _usernameController.text.trim();
    String phone = _phoneController.text.trim();
    String confirmPassword = _confirmPasswordController.text
        .trim(); // if you have confirm password field

    // Validate inputs
    if (email.isEmpty ||
        password.isEmpty ||
        username.isEmpty ||
        phone.isEmpty ||
        confirmPassword.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please fill all fields.")),
        );
      }
      return;
    }

    if (password.length < 6) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Password must be at least 6 characters long."),
          ),
        );
      }
      return;
    }

    if (password != confirmPassword) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Passwords do not match.")),
        );
      }
      return;
    }

    setState(() => _loading = true);

    try {
      final response = await http.post(
        Uri.parse('http://127.0.0.1:6000/register'), // Flask backend endpoint
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'email': email,
          'phone_number': phone,
          'password': password,
          'confirm_password': confirmPassword,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 201) {
        // Registration successful
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Registration successful"),
            ),
          );
        }
        // Optionally navigate to login page
        Navigator.pushReplacementNamed(context, '/login');
      } else {
        // Registration failed
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(data['message'] ?? "Registration failed")),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Sign Up", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      extendBodyBehindAppBar: true,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const WavyHeader(),
            Padding(
              padding: const EdgeInsets.all(30.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Create an Account',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 28,
                      color: kTextColor,
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Username Field
                  TextField(
                    controller: _usernameController,
                    keyboardType: TextInputType.text,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(
                        Icons.person_outline,
                        color: kAccentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Email Field
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: Icon(
                        Icons.email_outlined,
                        color: kAccentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Password Field
                  TextField(
                    controller: _passwordController,
                    decoration: const InputDecoration(
                      labelText: 'Password (min 6 characters)',
                      prefixIcon: Icon(Icons.lock_outline, color: kAccentColor),
                    ),
                    obscureText: true,
                  ),
                  const SizedBox(height: 20),
                  TextField(
  controller: _confirmPasswordController,
  decoration: const InputDecoration(
    labelText: 'Confirm Password',
    prefixIcon: Icon(Icons.lock_outline, color: kAccentColor),
  ),
  obscureText: true,
),

                  // Phone Number Field
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(
                        Icons.phone_android,
                        color: kAccentColor,
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        'Already have an account? Login!',
                        style: TextStyle(color: kPrimaryColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 58,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _signUp,
                      child: _loading
                          ? const CircularProgressIndicator(color: kCardColor)
                          : const Text('Sign Up'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// ----------------------------------------------------------------------------------

// ----------------------------------------------------------------------------------
// NEW FORGOT PASSWORD PAGE
// ----------------------------------------------------------------------------------
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

 Future<void> _resetPassword() async {
  String email = _emailController.text.trim();

  if (email.isEmpty) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter your email address.")),
      );
    }
    return;
  }

  setState(() => _loading = true);

  try {
    final response = await http.post(
      Uri.parse('http://127.0.0.1:6000/forgot-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(data['message'] ?? "Reset link sent successfully"),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.of(context).pop(); // Go back to login
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(data['message'] ?? "Error sending reset link"),
          backgroundColor: Colors.red,
        ),
      );
    }
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Network error: $e"), backgroundColor: Colors.red),
    );
  } finally {
    if (mounted) setState(() => _loading = false);
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Reset Password",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      extendBodyBehindAppBar: true,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const WavyHeader(),
            Padding(
              padding: const EdgeInsets.all(30.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Forgot your password?',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                      color: kTextColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Enter your email below and we will send you a password reset link.',
                    style: TextStyle(
                      fontSize: 16,
                      color: kTextColor.withOpacity(0.7),
                    ),
                  ),
                  const SizedBox(height: 30),
                  // Email Field
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: Icon(
                        Icons.email_outlined,
                        color: kAccentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  // Reset Button
                  SizedBox(
                    height: 58,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _resetPassword,
                      child: _loading
                          ? const CircularProgressIndicator(color: kCardColor)
                          : const Text('Send Reset Link'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// ----------------------------------------------------------------------------------



// ---------------------------
// CATEGORY SELECTION PAGE
// ---------------------------
class CategoriesSelectionPage extends StatelessWidget {
  const CategoriesSelectionPage({super.key});

  void _navigateToVideoList(BuildContext context, bool isPremium) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VideoListPage(isPremium: isPremium)),
    );
  }

  Widget _buildCategoryButton({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isPremium,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 20),
      child: InkWell(
        onTap: () => _navigateToVideoList(context, isPremium),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Row(
            children: [
              Icon(icon, size: 40, color: color),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 14, color: Colors.black.withOpacity(0.7))),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios,
                  size: 16, color: Colors.black.withOpacity(0.5)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Categories", style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.blue),
      ),
       drawer: const AppDrawer(),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text("Choose Your Viewing Experience",
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black)),
            const SizedBox(height: 20),
            _buildCategoryButton(
              context: context,
              title: "Normal Videos",
              subtitle: "Free, general-access video content.",
              icon: Icons.movie_outlined,
              color: Colors.orange,
              isPremium: false,
            ),
            _buildCategoryButton(
              context: context,
              title: "Premium Videos",
              subtitle: "Exclusive, high-quality subscriber content.",
              icon: Icons.workspace_premium,
              color: Colors.blue,
              isPremium: true,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------
// VIDEO LIST PAGE
// ---------------------------
class VideoListPage extends StatefulWidget {
  final bool isPremium;
  const VideoListPage({super.key, required this.isPremium});

  @override
  State<VideoListPage> createState() => _VideoListPageState();
}

class _VideoListPageState extends State<VideoListPage> {
  final Map<String, BetterPlayerController> _controllers = {};
  BetterPlayerController? _currentController;
  bool _loading = true;
 List<Map<String, String>> normalVideos = [];
List<Map<String, String>> premiumVideos = [];

  late String pageTitle;
  late Color titleColor;

  @override
  void initState() {
    super.initState();
    pageTitle = widget.isPremium ? "Premium Videos" : "Normal Videos";
    titleColor = widget.isPremium ? Colors.blue : Colors.orange;
    _fetchVideos();
  }

  Future<void> _fetchVideos() async {
  setState(() => _loading = true);
  final url = Uri.parse("http://127.0.0.1:6001/all_videos"); // Use 10.0.2.2 for Android emulator, localhost for web

  try {
    final response = await http.get(url);
    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      setState(() {
        // Separate Normal and Premium videos based on type
      normalVideos = (data['normal_videos'] as List<dynamic>)
    .map<Map<String, String>>((v) {
      final video = v as Map<String, dynamic>;
      return {
        "path": video['video_url']?.toString() ?? "",
        "title": video['title']?.toString() ?? "",
        "description": video['description']?.toString() ?? "",
      };
    }).toList();

premiumVideos = (data['premium_videos'] as List<dynamic>)
    .map<Map<String, String>>((v) {
      final video = v as Map<String, dynamic>;
      return {
        "path": video['video_url']?.toString() ?? "",
        "title": video['title']?.toString() ?? "",
        "description": video['description']?.toString() ?? "",
      };
    }).toList();

      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(data['message'] ?? "Failed to load videos")),
      );
    }
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Error fetching videos: $e")),
    );
  } finally {
    setState(() => _loading = false);
  }
}

  BetterPlayerController _getController(String path) {
    if (_controllers.containsKey(path)) {
      return _controllers[path]!;
    }

    final controller = BetterPlayerController(
      BetterPlayerConfiguration(
        autoPlay: false,
        aspectRatio: 16 / 9,
        fit: BoxFit.contain,
        controlsConfiguration: const BetterPlayerControlsConfiguration(enableFullscreen: true),
      ),
      betterPlayerDataSource: BetterPlayerDataSource(
        BetterPlayerDataSourceType.network,
        path,
      ),
    );

    controller.addEventsListener((event) {
      if (event.betterPlayerEventType == BetterPlayerEventType.play) {
        if (_currentController != null && _currentController != controller) {
          _currentController!.pause();
        }
        _currentController = controller;
      }
    });

    _controllers[path] = controller;
    return controller;
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

   final currentVideos = widget.isPremium ? premiumVideos : normalVideos;

  return Scaffold(
    appBar: AppBar(
      title: Text(pageTitle, style: TextStyle(color: Colors.black)),
      backgroundColor: Colors.white,
      iconTheme: const IconThemeData(color: Colors.blue),
    ),
    body: ListView.builder(
      itemCount: currentVideos.length,
      itemBuilder: (context, index) {
        final item = currentVideos[index];
        final path = item['path']!;
        final controller = _getController(path);

      
          return Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: BetterPlayer(controller: controller),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(item['title']!,
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold, color: titleColor)),
                  const SizedBox(height: 6),
                  Text(item['description']!, style: const TextStyle(color: Colors.black54)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------
// SIMPLE VIDEO PLAYER PAGE
// ---------------------------
class VideoPlayerPage extends StatelessWidget {
  final String videoUrl;
  final String title;
  const VideoPlayerPage({super.key, required this.videoUrl, required this.title});

  @override
  Widget build(BuildContext context) {
    final controller = BetterPlayerController(
      BetterPlayerConfiguration(autoPlay: true),
      betterPlayerDataSource: BetterPlayerDataSource(
        BetterPlayerDataSourceType.network,
        videoUrl,
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: BetterPlayer(controller: controller),
    );
  }
}


/* -------------------------
   FULLSCREEN BetterPlayer
------------------------- */
class FullscreenBetterPlayerPage extends StatelessWidget {
  final String videoUrl;
  const FullscreenBetterPlayerPage({super.key, required this.videoUrl});

  @override
  Widget build(BuildContext context) {
    final savedPosition = VideoPlaybackManager.getPosition(videoUrl);

    final controller = BetterPlayerController(
      BetterPlayerConfiguration(
        autoPlay: true,
        fit: BoxFit.contain,
        startAt: savedPosition,
        controlsConfiguration: const BetterPlayerControlsConfiguration(
          customControlsBuilder: _customControlsBuilder,
        ),
      ),
      betterPlayerDataSource: BetterPlayerDataSource(
        BetterPlayerDataSourceType.network,
        videoUrl,
      ),
    );

    controller.addEventsListener((event) {
      if (event.betterPlayerEventType == BetterPlayerEventType.pause) {
        final currentPosition =
            controller.videoPlayerController?.value.position ?? Duration.zero;
        VideoPlaybackManager.savePosition(videoUrl, currentPosition);
      }
      if (event.betterPlayerEventType == BetterPlayerEventType.finished) {
        VideoPlaybackManager.clearPosition(videoUrl);
      }
    });

    controller.videoPlayerController!.addListener(() {
      final value = controller.videoPlayerController!.value;
      // 💥 Confirmed FIX: Using value.isInitialized
      if (value.initialized &&
          value.duration != null &&
          !value.isPlaying &&
          value.position >= value.duration!) {
        controller.dispose();
      }
    });

    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(child: BetterPlayer(controller: controller)),
    );
  }
}

// -----------------------------------------------------------------------------
// CUSTOM CONTROLS (WITH YOUTUBE-STYLE THUMBNAIL PREVIEW)
// -----------------------------------------------------------------------------
class CustomVideoControls extends StatefulWidget {
  final BetterPlayerController controller;
  const CustomVideoControls({super.key, required this.controller});

  @override
  State<CustomVideoControls> createState() => _CustomVideoControlsState();
}

class _CustomVideoControlsState extends State<CustomVideoControls> {
  Duration _currentPosition = Duration.zero;
  Duration _videoLength = Duration.zero;
  bool _isDragging = false;
  double _dragValue = 0;
  bool _isPlaying = false;
  bool _isFullScreen = false;

  String? _previewThumbnailPath;
  int _lastRequestedThumbnailMs = -1;

  @override
  void initState() {
    super.initState();
    // Use the official BetterPlayerEvent constants
    widget.controller.videoPlayerController?.addListener(_updatePosition);
    widget.controller.addEventsListener(_onBetterPlayerEvent);
    _isFullScreen = widget.controller.isFullScreen;
  }

  @override
  void dispose() {
    widget.controller.videoPlayerController?.removeListener(_updatePosition);
    widget.controller.removeEventsListener(_onBetterPlayerEvent);
    super.dispose();
  }

  // 💥 FIX: Directly calls VideoThumbnail instead of the broken BetterPlayerUtils wrapper 💥
  Future<void> _generateThumbnail(double seekSeconds) async {
    final seekTimeMs = (seekSeconds * 1000).toInt();

    if (_lastRequestedThumbnailMs != -1 &&
        (seekTimeMs - _lastRequestedThumbnailMs).abs() < 500) {
      return;
    }

    setState(() {
      _previewThumbnailPath = null;
      _lastRequestedThumbnailMs = seekTimeMs;
    });

    final videoUrl = widget.controller.betterPlayerDataSource?.url;
    if (videoUrl == null) return;

    // Get temporary directory path (requires path_provider)
    final tempDir = await getTemporaryDirectory();

    try {
      final thumbnailPath = await VideoThumbnail.thumbnailFile(
        video: videoUrl,
        thumbnailPath: tempDir.path,
        timeMs: seekTimeMs,
        quality: 50,
        maxWidth: 120,
      );

      if (mounted && thumbnailPath != null) {
        setState(() {
          _previewThumbnailPath = thumbnailPath;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _previewThumbnailPath = null;
        });
        // print('Thumbnail generation failed: $e'); // Enable for debugging
      }
    }
  }

  void _onBetterPlayerEvent(BetterPlayerEvent event) {
    if (!mounted) return;

    // 💥 FIX: Using correct enum values
    if (event.betterPlayerEventType == BetterPlayerEventType.openFullscreen ||
        event.betterPlayerEventType == BetterPlayerEventType.hideFullscreen) {
      setState(() {
        _isFullScreen = widget.controller.isFullScreen;
      });
    }
  }

  void _updatePosition() {
    if (!mounted) return;

    final position =
        widget.controller.videoPlayerController?.value.position ??
        Duration.zero;
    final duration =
        widget.controller.videoPlayerController?.value.duration ??
        Duration.zero;
    final isPlaying =
        widget.controller.videoPlayerController?.value.isPlaying ?? false;

    if (!_isDragging) {
      setState(() {
        _currentPosition = position;
        _videoLength = duration;
        _isPlaying = isPlaying;
      });
    }
  }

  void _togglePlayPause() {
    if (_isPlaying) {
      widget.controller.pause();
    } else {
      widget.controller.play();
    }
  }

  void _toggleFullscreen() {
    if (_isFullScreen) {
      widget.controller.exitFullScreen();
    } else {
      widget.controller.enterFullScreen();
    }
  }

  // Helper to format Duration to MM:SS or HH:MM:SS
  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "${duration.inHours > 0 ? '${twoDigits(duration.inHours)}:' : ''}$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    // Show controls only when video is not playing or if the user is dragging the slider
    final bool showControls = !_isPlaying || _isDragging;

    return Stack(
      children: [
        // Play/Pause Overlay Button (Placed above everything else in the stack)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _togglePlayPause,
          child: Center(
            child: AnimatedOpacity(
              opacity: showControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 300),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.4),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isPlaying ? Icons.pause : Icons.play_arrow,
                  size: 50,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),

        // Control Bar (Placed at the bottom of the stack)
        Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedOpacity(
            opacity: showControls ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 300),
            child: Container(
              height: 40,
              color: Colors.black.withOpacity(0.4),
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Row(
                children: [
                  Text(
                    _formatDuration(_currentPosition),
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  const SizedBox(width: 8),

                  // Progress Slider
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final sliderWidth = constraints.maxWidth;
                        // Calculate the normalized position (0 to 1) of the drag thumb
                        double normalizedDrag =
                            (_dragValue / _videoLength.inSeconds).clamp(
                              0.0,
                              1.0,
                            );

                        // We need to offset the thumbnail so its center aligns with the thumb
                        // Final position is normalized * width - (thumbnail width / 2)
                        double leftPosition =
                            (normalizedDrag * sliderWidth) - 60;

                        // Clamp the position so it stays within the bounds of the control bar
                        leftPosition = leftPosition.clamp(0, sliderWidth - 120);

                        return Theme(
                          data: Theme.of(context).copyWith(
                            sliderTheme: SliderThemeData(
                              trackHeight: 4.0,
                              thumbColor: kPrimaryColor,
                              activeTrackColor: kPrimaryColor,
                              inactiveTrackColor: kCardColor.withOpacity(0.5),
                              overlayColor: kPrimaryColor.withOpacity(0.3),
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6.0,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 10.0,
                              ),
                            ),
                          ),
                          child: Stack(
                            alignment: Alignment.bottomCenter,
                            children: [
                              // --- THUMBNAIL PREVIEW WIDGET ---
                              if (_isDragging && _previewThumbnailPath != null)
                                Positioned(
                                  bottom: 40, // Position above the slider
                                  left: leftPosition, // Calculated X position
                                  child: Container(
                                    width:
                                        120, // Must match thumbnail generation width
                                    height: 70,
                                    decoration: BoxDecoration(
                                      color: Colors.black,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      // Image.file requires dart:io import
                                      child: Image.file(
                                        File(_previewThumbnailPath!),
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                const Center(
                                                  child: Icon(
                                                    Icons.error,
                                                    color: Colors.red,
                                                  ),
                                                ),
                                      ),
                                    ),
                                  ),
                                ),
                              // --- END THUMBNAIL PREVIEW ---

                              // Actual Slider
                              Slider(
                                min: 0,
                                max: _videoLength.inSeconds.toDouble(),
                                value: _isDragging
                                    ? _dragValue
                                    : _currentPosition.inSeconds
                                          .toDouble()
                                          .clamp(
                                            0,
                                            _videoLength.inSeconds.toDouble(),
                                          ),
                                onChangeStart: (_) {
                                  setState(() => _isDragging = true);
                                },
                                onChanged: (value) {
                                  setState(() => _dragValue = value);
                                  _generateThumbnail(
                                    value,
                                  ); // GENERATE THUMBNAIL HERE
                                },
                                onChangeEnd: (value) {
                                  setState(() {
                                    _isDragging = false;
                                    _previewThumbnailPath = null;
                                    _lastRequestedThumbnailMs = -1;
                                    widget.controller.seekTo(
                                      Duration(seconds: value.toInt()),
                                    );
                                  });
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),

                  Text(
                    _formatDuration(_videoLength),
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),

                  // Fullscreen Toggle Button
                  IconButton(
                    icon: Icon(
                      _isFullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                      color: Colors.white,
                      size: 24,
                    ),
                    onPressed: _toggleFullscreen,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/* -------------------------
   Helper for BetterPlayer custom controls
------------------------- */
Widget _customControlsBuilder(
  BetterPlayerController controller,
  Function(bool vis) onPlayerVisibilityChanged,
) {
  return CustomVideoControls(controller: controller);
}
