import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:dio/dio.dart';
import 'magic_dashboard.dart';

void main() {
  runApp(const ProposeApp());
}

class ProposeApp extends StatelessWidget {
  const ProposeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'For You',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6A11CB),
          brightness: Brightness.dark,
        ),
      ),
      home: const ProposeHome(),
    );
  }
}

class ProposeHome extends StatefulWidget {
  const ProposeHome({super.key});

  @override
  State<ProposeHome> createState() => _ProposeHomeState();
}

class _ProposeHomeState extends State<ProposeHome> {
  final TextEditingController _passController = TextEditingController();
  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    validateStatus: (status) => status != null && status < 500,
  ));
  bool _isError = false;
  String _errorMessage = "";
  bool _isLoading = false;

  // 🚀 Syncing with provided server reference
  static const String BASE_URL = "https://awhirl-digestibly-refugio.ngrok-free.dev";

  // 🛡️ Pooja's Secure Server-Side Gateway
  Future<void> _attemptLogin() async {
    final pass = _passController.text;
    if (pass.isEmpty) return;

    setState(() {
      _isLoading = true;
      _isError = false;
    });

    final startTime = DateTime.now();
    try {
      final response = await _dio.post(
        '$BASE_URL/api/logi',
        data: {'password': pass},
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'ngrok-skip-browser-warning': 'true',
          },
        ),
      );

      if (response.statusCode == 200) {
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => MagicDashboard(
                secretPassword: pass,
                baseUrl: BASE_URL,
              ),
            ),
          );
        }
      } else if (response.statusCode == 401) {
        setState(() {
          _isError = true;
          _errorMessage = "Wrong Secret Password! 😠";
        });
      } else {
        setState(() {
          _isError = true;
          _errorMessage = "Server Error: ${response.statusCode}";
        });
      }
    } catch (e) {
      print("Login error: $e");
      
      // ⏳ If it failed too fast (e.g. instant network error), wait to reach ~10s as requested
      final elapsed = DateTime.now().difference(startTime).inSeconds;
      if (elapsed < 10) {
        await Future.delayed(Duration(seconds: 10 - elapsed));
      }

      if (mounted) {
        setState(() {
          _isError = true;
          _errorMessage = "Server offline... ⏳ (Checked for 15s)";
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050510),
      body: Stack(
        children: [
          // Premium Background Gradient
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.5,
                colors: [Color(0xFF1A1A3A), Color(0xFF050510)],
              ),
            ),
          ).animate().fadeIn(duration: 2.seconds),

          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Pooja's Avatar/Icon
                  const Icon(
                    Icons.dashboard_customize_outlined,
                    color: Colors.blueAccent,
                    size: 80,
                  ).animate(onPlay: (c) => c.repeat(reverse: true))
                   .shimmer(duration: 3.seconds)
                   .scale(begin: const Offset(1, 1), end: const Offset(1.1, 1.1)),

                  const SizedBox(height: 24),
                  
                  Text(
                    "System Dashboard",
                    style: GoogleFonts.orbitron(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 2,
                    ),
                  ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.2, end: 0),

                  const SizedBox(height: 12),

                  Text(
                    "Secure connection required to access \nthe remote management system.",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ).animate().fadeIn(delay: 800.ms),

                  const SizedBox(height: 48),

                  // Secure Login Field
                  Container(
                    constraints: const BoxConstraints(maxWidth: 400),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _isError ? Colors.redAccent : Colors.white10),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: _passController,
                      obscureText: true,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        hintText: "Enter System Secret Key...",
                        hintStyle: TextStyle(color: Colors.white24),
                        border: InputBorder.none,
                        icon: Icon(Icons.vpn_key_outlined, color: Colors.blueAccent),
                      ),
                      onSubmitted: (_) => _attemptLogin(),
                    ),
                  ).animate().fadeIn(delay: 1.seconds).scale(),

                  if (_isError)
                    Padding(
                      padding: const EdgeInsets.only(top: 12.0),
                      child: Text(
                        _errorMessage,
                        style: GoogleFonts.poppins(color: Colors.redAccent, fontSize: 13),
                      ),
                    ).animate().shake(),

                  const SizedBox(height: 32),

                  // Primary Action Button
                  SizedBox(
                    width: 200,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _attemptLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: _isLoading 
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : Text("LOG IN", style: GoogleFonts.orbitron(fontWeight: FontWeight.bold)),
                    ),
                  ).animate().fadeIn(delay: 1.2.seconds),
                  
                  const SizedBox(height: 64),
                  
                  const Text(
                    "© 2026 Remote Control Systems",
                    style: TextStyle(color: Colors.white10, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
