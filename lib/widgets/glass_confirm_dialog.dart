import 'dart:ui';

import 'package:flutter/material.dart';

import '../tema_ayarlari.dart';

/// Uygulama genelinde düz AlertDialog yerine kullanılan,
/// tema uyumlu kalın buzlu cam (Liquid Glass) onay / bilgi penceresi.
class GlassConfirmDialog extends StatelessWidget {
  final String baslik;
  final String aciklama;
  final IconData ikon;
  final String onayMetni;
  final String? iptalMetni;
  final bool tehlikeliMi;

  const GlassConfirmDialog({
    super.key,
    required this.baslik,
    required this.aciklama,
    this.ikon = Icons.info_outline_rounded,
    this.onayMetni = 'Tamam',
    this.iptalMetni,
    this.tehlikeliMi = false,
  });

  static Future<bool> sor({
    required BuildContext context,
    required String baslik,
    required String aciklama,
    IconData ikon = Icons.help_outline_rounded,
    String onayMetni = 'Onayla',
    String? iptalMetni = 'Vazgeç',
    bool tehlikeliMi = false,
  }) async {
    final sonuc = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      builder:
          (_) => GlassConfirmDialog(
            baslik: baslik,
            aciklama: aciklama,
            ikon: ikon,
            onayMetni: onayMetni,
            iptalMetni: iptalMetni,
            tehlikeliMi: tehlikeliMi,
          ),
    );
    return sonuc == true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppTheme.primary(context, listen: false);
    final gradient = AppTheme.gradient(context, listen: false);
    final accentColor = tehlikeliMi ? Colors.red.shade500 : primary;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors:
                    isDark
                        ? [
                          const Color(0xFF131922).withValues(alpha: 0.94),
                          const Color(0xFF0A0E15).withValues(alpha: 0.97),
                        ]
                        : [
                          Colors.white.withValues(alpha: 0.94),
                          const Color(0xFFF0F6F9).withValues(alpha: 0.97),
                        ],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color:
                    isDark
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.white.withValues(alpha: 0.90),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.18),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.32),
                    ),
                  ),
                  child: Icon(ikon, color: accentColor, size: 24),
                ),
                const SizedBox(height: 14),
                Text(
                  baslik,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF102A43),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  aciklama,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.42,
                    color: isDark ? Colors.white70 : const Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    if (iptalMetni != null) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(
                              color:
                                  isDark
                                      ? Colors.white.withValues(alpha: 0.16)
                                      : Colors.black.withValues(alpha: 0.14),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            iptalMetni!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => Navigator.of(context).pop(true),
                          borderRadius: BorderRadius.circular(14),
                          child: Ink(
                            padding: const EdgeInsets.symmetric(vertical: 12.5),
                            decoration: BoxDecoration(
                              gradient:
                                  tehlikeliMi
                                      ? LinearGradient(
                                        colors: [
                                          Colors.red.shade600,
                                          Colors.red.shade500,
                                        ],
                                      )
                                      : LinearGradient(colors: gradient),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: accentColor.withValues(alpha: 0.28),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                onayMetni,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
