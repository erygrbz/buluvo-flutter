import "package:flutter/material.dart";

import "../tema.dart";

/// Acilis ekrani — uygulama ilk acildiginda gosterilen Buluvo karsilamasi.
/// Oturum kontrolu arka planda yapilirken bu ekran durur.
class AcilisEkrani extends StatelessWidget {
  const AcilisEkrani({super.key});

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: blvGecis),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(36),
                  ),
                  child: const Icon(Icons.favorite, color: Colors.white, size: 62),
                ),
                const SizedBox(height: 22),
                const Text(
                  "BULUVO",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 7,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Arkadaslik ve sohbet",
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                const SizedBox(
                  height: 26,
                  width: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
