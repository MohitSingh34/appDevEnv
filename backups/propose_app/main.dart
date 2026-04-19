import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';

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
  bool _showFinal = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Animated Background
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2575FC), Color(0xFF6A11CB)],
              ),
            ),
          ).animate().fadeIn(duration: 1.5.seconds),

          // Content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Center(
                child: _showFinal ? _buildFinalScreen() : _buildInitialScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInitialScreen() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.code,
          color: Colors.white,
          size: 80,
        )
            .animate(onPlay: (controller) => controller.repeat(reverse: true))
            .shimmer(duration: 2.seconds, color: Colors.blueAccent)
            .scale(begin: const Offset(1, 1), end: const Offset(1.1, 1.1), curve: Curves.easeInOut),
        const SizedBox(height: 32),
        Text(
          'Crafting Code with Love',
          style: GoogleFonts.poppins(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: -0.5,
          ),
          textAlign: TextAlign.center,
        ).animate().fadeIn(delay: 500.ms, duration: 800.ms).slideY(begin: 0.2, end: 0),
        const SizedBox(height: 16),
        Text(
          'I spent 20 minutes perfecting this just to see you smile. ❤️',
          style: GoogleFonts.poppins(
            fontSize: 16,
            color: Colors.white70,
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ).animate().fadeIn(delay: 1.seconds, duration: 800.ms),
        const SizedBox(height: 64),
        ElevatedButton(
          onPressed: () => setState(() => _showFinal = true),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF6A11CB),
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            elevation: 10,
          ),
          child: Text(
            'Open Your Surprise',
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        )
            .animate(onPlay: (controller) => controller.repeat(reverse: true))
            .shimmer(duration: 3.seconds, color: Colors.purple.withOpacity(0.3))
            .scale(begin: const Offset(1, 1), end: const Offset(1.05, 1.05), curve: Curves.easeInOut),
      ],
    );
  }

  Widget _buildFinalScreen() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.favorite,
          color: Colors.white,
          size: 150,
        ).animate().scale(duration: 600.ms, curve: Curves.elasticOut).shake(duration: 1.seconds).shimmer(duration: 2.seconds),
        const SizedBox(height: 40),
        Text(
          'Will You Code With Me Forever?',
          style: GoogleFonts.playfairDisplay(
            fontSize: 36,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontStyle: FontStyle.italic,
          ),
          textAlign: TextAlign.center,
        ).animate().fadeIn(duration: 1.seconds).slideY(begin: 0.3, end: 0),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.2)),
          ),
          child: Column(
            children: [
              Text(
                'You are the logic to my main(), the style to my CSS, and the prompt to my existence.',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  color: Colors.white,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                '— Yours Truly, Pooja ❤️',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ).animate().fadeIn(delay: 500.ms).scale(duration: 600.ms, curve: Curves.easeOutBack),
        const SizedBox(height: 48),
        TextButton(
          onPressed: () => setState(() => _showFinal = false),
          child: Text(
            'Go Back',
            style: GoogleFonts.poppins(color: Colors.white54),
          ),
        ),
      ],
    );
  }
}
