import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class YasakliKullaniciEkrani extends StatelessWidget {
  final String? sebep;
  const YasakliKullaniciEkrani({super.key, this.sebep});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.red.withValues(alpha: 0.4), width: 2),
                ),
                child: const Icon(
                  Icons.block_rounded,
                  size: 48,
                  color: Colors.redAccent,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Hesabınız Kalıcı Olarak Engellendi',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                sebep != null && sebep!.isNotEmpty
                    ? 'Gerekçe: $sebep\n\nTopluluk kurallarını veya kullanım koşullarını ihlal ettiğiniz için bu hesap ve e-posta adresi sistem yöneticisi tarafından süresiz olarak yasaklanmıştır.'
                    : 'Topluluk kurallarını veya kullanım koşullarını ihlal ettiğiniz için bu hesap ve e-posta adresi sistem yöneticisi tarafından süresiz olarak yasaklanmıştır.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.white54, size: 18),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bu e-posta adresiyle yeniden kayıt olunamaz ve platforma erişilemez.',
                        style: TextStyle(color: Colors.white60, fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text(
                    'Oturumu Kapat',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  onPressed: () async {
                    await FirebaseAuth.instance.signOut();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

