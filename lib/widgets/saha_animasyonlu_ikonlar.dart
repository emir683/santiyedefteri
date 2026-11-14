import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_lucide_animated/flutter_lucide_animated.dart' as la;
import 'package:lottie/lottie.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../performance_provider.dart';

/// İkonun sahip olacağı mikro-animasyon karakteri
enum SahaIkonHareketTipi {
  otomatik,
  nefesAlan, // Yumuşak büyüme-küçülme ve parıltı
  salinan, // Vinç, terazi, el aleti salınımı
  ziplayan, // Baret, ekip, konum pini dikey süzülme
  donen, // Dişli, senkronizasyon, beton mikseri dönüşü
  radarDalga, // Canlı yayın / pazar radarı halka yayılımı
  muhurParilti, // Noter mührü, resmi sözleşme, kalkan parıltısı
  acilTitreme, // Acil ilan, bildirim, yıldırım mikro-titreşimi
  cekicVurus, // İnşaat işçiliği / usta darbeli hareket
}

/// lucide-animated.com (pqoqubbw/icons) & flutter_lucide_animated tabanlı
/// Şantiye / İnşaat özel SVG vektör animasyon tanımları ve eşleştirici.
class SahaLucideIkonSeti {
  SahaLucideIkonSeti._();

  /// [hard-hat] Baret / Şantiye Şefi / Mühendis animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData hardHat = la.LucideAnimatedIconData(
    name: 'hard-hat',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    animation: la.TranslateKeyframeAnimation(
      keyframesX: [0],
      keyframesY: [0, -2.2, 0.6, 0],
      duration: Duration(milliseconds: 520),
      curve: Curves.easeOutBack,
    ),
    elements: [
      la.PathElement(
        d: 'M10 10V5a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v5',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 420),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M14 6a6 6 0 0 1 6 6v3',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 450),
          delay: Duration(milliseconds: 60),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M4 15v-3a6 6 0 0 1 6-6',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 450),
          delay: Duration(milliseconds: 60),
          curve: Curves.easeOut,
        ),
      ),
      la.RectElement(
        x: 2,
        y: 15,
        width: 20,
        height: 4,
        rx: 1,
        ry: 1,
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 400),
          delay: Duration(milliseconds: 100),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [building-2] Müteahhit / Kurumsal Şantiye / Proje animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData building2 = la.LucideAnimatedIconData(
    name: 'building-2',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    elements: [
      la.PathElement(
        d: 'M6 22V4a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v18Z',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 480),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M6 12H4a2 2 0 0 0-2 2v6a2 2 0 0 0 2 2h2',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 420),
          delay: Duration(milliseconds: 80),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M18 9h2a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-2',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 420),
          delay: Duration(milliseconds: 120),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M10 6h4',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 300),
          delay: Duration(milliseconds: 150),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M10 10h4',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 300),
          delay: Duration(milliseconds: 190),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M10 14h4',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 300),
          delay: Duration(milliseconds: 230),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M10 18h4',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 300),
          delay: Duration(milliseconds: 270),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [hammer] Usta / Kalfa / Kalıp & Çekiç animasyonlu SVG ikonu (Dönmesiz Çizim Efekti)
  static const la.LucideAnimatedIconData hammer = la.LucideAnimatedIconData(
    name: 'hammer',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    animation: la.ScaleKeyframeAnimation(
      keyframes: [0.92, 1.05, 1.0],
      duration: Duration(milliseconds: 440),
      curve: Curves.easeOutBack,
    ),
    elements: [
      la.PathElement(
        d: 'm15 12-8.373 8.373a1 1 0 1 1-3-3L12 9',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 420),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'm18 15 4-4',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 380),
          delay: Duration(milliseconds: 60),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'm21.5 11.5-1.914-1.914A2 2 0 0 1 19 8.172V7l-2.26-2.26a6 6 0 0 0-4.202-1.756L9 2.96l.92.82A6.18 6.18 0 0 1 12 8.4V10l2 2h1.172a2 2 0 0 1 1.414.586L18.5 14.5',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 460),
          delay: Duration(milliseconds: 80),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [paint-roller] İnce İşler / Boya & Alçı Rulosu animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData paintRoller =
      la.LucideAnimatedIconData(
        name: 'paint-roller',
        viewBoxWidth: 24.0,
        viewBoxHeight: 24.0,
        strokeWidth: 2.0,
        animation: la.ScaleKeyframeAnimation(
          keyframes: [0.94, 1.04, 1.0],
          duration: Duration(milliseconds: 440),
          curve: Curves.easeOutCubic,
        ),
        elements: [
          la.RectElement(
            x: 2,
            y: 2,
            width: 16,
            height: 6,
            rx: 2,
            ry: 2,
            animation: la.PathLengthAnimation(
              from: 0,
              to: 1,
              duration: Duration(milliseconds: 420),
              curve: Curves.easeOut,
            ),
          ),
          la.PathElement(
            d: 'M10 16v-2a2 2 0 0 1 2-2h8a2 2 0 0 0 2-2V7a2 2 0 0 0-2-2h-2',
            animation: la.PathLengthAnimation(
              from: 0,
              to: 1,
              duration: Duration(milliseconds: 420),
              delay: Duration(milliseconds: 70),
              curve: Curves.easeOut,
            ),
          ),
          la.RectElement(
            x: 8,
            y: 16,
            width: 4,
            height: 6,
            rx: 1,
            ry: 1,
            animation: la.PathLengthAnimation(
              from: 0,
              to: 1,
              duration: Duration(milliseconds: 380),
              delay: Duration(milliseconds: 120),
              curve: Curves.easeOut,
            ),
          ),
        ],
      );

  /// [stamp] Noter Mührü / Resmi Sözleşme Onayı animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData stamp = la.LucideAnimatedIconData(
    name: 'stamp',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    animation: la.TranslateKeyframeAnimation(
      keyframesX: [0],
      keyframesY: [0, -2.5, 1.5, 0],
      duration: Duration(milliseconds: 480),
      curve: Curves.easeOutBack,
    ),
    elements: [
      la.PathElement(
        d: 'M5 22h14',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 360),
          delay: Duration(milliseconds: 120),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M19.27 13.73A2.5 2.5 0 0 0 17.5 13h-11A2.5 2.5 0 0 0 4 15.5V17a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-1.5c0-.66-.26-1.3-.73-1.77Z',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 440),
          delay: Duration(milliseconds: 60),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M14 13V8.5C14 7 15 7 15 5a3 3 0 0 0-6 0c0 2 1 2 1 3.5V13',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 440),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [brick-wall] Kaba İnşaat / Duvar & Betonarme animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData brickWall = la.LucideAnimatedIconData(
    name: 'brick-wall',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    elements: [
      la.RectElement(
        x: 3,
        y: 3,
        width: 18,
        height: 18,
        rx: 2,
        ry: 2,
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 440),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M12 9v6',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 340),
          delay: Duration(milliseconds: 60),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M16 15v6',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 340),
          delay: Duration(milliseconds: 90),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M16 3v6',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 340),
          delay: Duration(milliseconds: 120),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M3 15h18',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 380),
          delay: Duration(milliseconds: 80),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M3 9h18',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 380),
          delay: Duration(milliseconds: 40),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M8 15v6',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 340),
          delay: Duration(milliseconds: 140),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M8 3v6',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 340),
          delay: Duration(milliseconds: 160),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [compass] Mimari / Mühendislik / Harita Pusulası animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData compass = la.LucideAnimatedIconData(
    name: 'compass',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    elements: [
      la.CircleElement(
        cx: 12,
        cy: 12,
        r: 10,
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 450),
          curve: Curves.easeOut,
        ),
      ),
      la.PolygonElement(
        points: '16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76',
        animation: la.ScaleKeyframeAnimation(
          keyframes: [0.75, 1.08, 1.0],
          duration: Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
        ),
      ),
    ],
  );

  /// [wallet] Finans / Cüzdan / Kasa animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData wallet = la.LucideAnimatedIconData(
    name: 'wallet',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    elements: [
      la.PathElement(
        d: 'M19 7V4a1 1 0 0 0-1-1H5a2 2 0 0 0 0 4h15a1 1 0 0 1 1 1v4h-3a2 2 0 0 0 0 4h3a1 1 0 0 0 1-1v-2a1 1 0 0 0-1-1',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 440),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M3 5v14a2 2 0 0 0 2 2h15a1 1 0 0 0 1-1v-4',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 420),
          delay: Duration(milliseconds: 60),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [house] Ana Menü / Genel Özet animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData house = la.LucideAnimatedIconData(
    name: 'house',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    elements: [
      la.PathElement(
        d: 'M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 420),
          delay: Duration(milliseconds: 80),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 460),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [store] Şantiye Pazarı / Tedarikçi Mağazası animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData store = la.LucideAnimatedIconData(
    name: 'store',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    animation: la.ScaleKeyframeAnimation(
      keyframes: [0.94, 1.06, 1.0],
      duration: Duration(milliseconds: 440),
      curve: Curves.easeOutBack,
    ),
    elements: [
      la.PathElement(
        d: 'm2 7 4.41-4.41A2 2 0 0 1 7.83 2h8.34a2 2 0 0 1 1.42.59L22 7',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 420),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M4 12v8a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-8',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 440),
          delay: Duration(milliseconds: 60),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M15 22v-4a2 2 0 0 0-2-2h-2a2 2 0 0 0-2 2v4',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 380),
          delay: Duration(milliseconds: 110),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M2 7h20',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 360),
          delay: Duration(milliseconds: 40),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [phone-call] Hemen Ara / İletişim animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData phoneCall = la.LucideAnimatedIconData(
    name: 'phone-call',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    animation: la.ScaleKeyframeAnimation(
      keyframes: [0.92, 1.06, 1.0],
      duration: Duration(milliseconds: 440),
      curve: Curves.easeOutBack,
    ),
    elements: [
      la.PathElement(
        d: 'M22 16.92v3a2 2 0 0 1-2.18 2 19.79 19.79 0 0 1-8.63-3.07 19.5 19.5 0 0 1-6-6 19.79 19.79 0 0 1-3.07-8.67A2 2 0 0 1 4.11 2h3a2 2 0 0 1 2 1.72 12.84 12.84 0 0 0 .7 2.81 2 2 0 0 1-.45 2.11L8.09 9.91a16 16 0 0 0 6 6l1.27-1.27a2 2 0 0 1 2.11-.45 12.84 12.84 0 0 0 2.81.7A2 2 0 0 1 22 16.92z',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 420),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M14.05 2a9 9 0 0 1 8 7.94',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 380),
          delay: Duration(milliseconds: 80),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M14.05 6A5 5 0 0 1 18 10',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 380),
          delay: Duration(milliseconds: 140),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [heart] Favori Kalp animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData heart = la.LucideAnimatedIconData(
    name: 'heart',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    animation: la.ScaleKeyframeAnimation(
      keyframes: [1.0, 1.18, 0.96, 1.0],
      duration: Duration(milliseconds: 440),
      curve: Curves.easeOutBack,
    ),
    elements: [
      la.PathElement(
        d: 'M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 440),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [bell] Bildirim Çanı animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData bell = la.LucideAnimatedIconData(
    name: 'bell',
    viewBoxWidth: 24.0,
    viewBoxHeight: 24.0,
    strokeWidth: 2.0,
    animation: la.ScaleKeyframeAnimation(
      keyframes: [0.92, 1.06, 1.0],
      duration: Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
    ),
    elements: [
      la.PathElement(
        d: 'M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 420),
          curve: Curves.easeOut,
        ),
      ),
      la.PathElement(
        d: 'M10.3 21a1.94 1.94 0 0 0 3.4 0',
        animation: la.PathLengthAnimation(
          from: 0,
          to: 1,
          duration: Duration(milliseconds: 360),
          delay: Duration(milliseconds: 80),
          curve: Curves.easeOut,
        ),
      ),
    ],
  );

  /// [check-circle] Onay / Tamamlandı animasyonlu SVG ikonu
  static const la.LucideAnimatedIconData checkCircle =
      la.LucideAnimatedIconData(
        name: 'check-circle',
        viewBoxWidth: 24.0,
        viewBoxHeight: 24.0,
        strokeWidth: 2.0,
        elements: [
          la.PathElement(
            d: 'M22 11.08V12a10 10 0 1 1-5.93-9.14',
            animation: la.PathLengthAnimation(
              from: 0,
              to: 1,
              duration: Duration(milliseconds: 420),
              curve: Curves.easeOut,
            ),
          ),
          la.PathElement(
            d: 'm9 11 3 3L22 4',
            animation: la.PathLengthAnimation(
              from: 0,
              to: 1,
              duration: Duration(milliseconds: 380),
              delay: Duration(milliseconds: 100),
              curve: Curves.easeOutBack,
            ),
          ),
        ],
      );

  /// Material `Icons.*` veya `LucideIcons.*` verisini doğrudan
  /// `flutter_lucide_animated` (`lucide-animated.com`) SVG animasyonuna eşler.
  /// Hem `_outlined` hem `_rounded` varyantları birebir aynı ikona eşlenerek
  /// sekme geçişlerinde ikon değişimi önlenir.
  static la.LucideAnimatedIconData? eslestir(IconData icon) {
    // 1. İnşaat, Şantiye, Müteahhit, Kalfa, Usta İkonları
    if (icon == Icons.domain_rounded ||
        icon == Icons.domain_outlined ||
        icon == Icons.business_rounded ||
        icon == Icons.business_outlined ||
        icon == Icons.apartment_rounded ||
        icon == Icons.apartment_outlined ||
        icon == Icons.domain_add_rounded ||
        icon == Icons.location_city_rounded ||
        icon == LucideIcons.building2 ||
        icon == LucideIcons.building) {
      return building2;
    }
    if (icon == Icons.engineering_rounded ||
        icon == Icons.engineering_outlined ||
        icon == Icons.construction_rounded ||
        icon == Icons.construction_outlined ||
        icon == Icons.precision_manufacturing_rounded ||
        icon == Icons.precision_manufacturing_outlined ||
        icon == Icons.safety_divider_rounded ||
        icon == LucideIcons.hardHat) {
      return hardHat;
    }
    if (icon == Icons.handyman_rounded ||
        icon == Icons.handyman_outlined ||
        icon == Icons.carpenter_rounded ||
        icon == Icons.hardware_rounded ||
        icon == Icons.build_rounded ||
        icon == Icons.build_outlined ||
        icon == Icons.build_circle_rounded ||
        icon == Icons.plumbing_rounded ||
        icon == LucideIcons.hammer ||
        icon == LucideIcons.wrench ||
        icon == LucideIcons.pickaxe) {
      return hammer;
    }
    if (icon == Icons.format_paint_rounded ||
        icon == Icons.format_paint_outlined ||
        icon == Icons.brush_rounded ||
        icon == Icons.imagesearch_roller_rounded ||
        icon == LucideIcons.paintRoller ||
        icon == LucideIcons.paintbrush) {
      return paintRoller;
    }
    if (icon == Icons.foundation_rounded ||
        icon == Icons.grid_view_rounded ||
        icon == Icons.view_module_rounded ||
        icon == LucideIcons.brickWall) {
      return brickWall;
    }
    if (icon == Icons.architecture_rounded ||
        icon == Icons.calculate_rounded ||
        icon == Icons.calculate_outlined ||
        icon == Icons.explore_rounded ||
        icon == Icons.map_rounded ||
        icon == LucideIcons.compass) {
      return compass;
    }

    // 2. Ekip, İşçi, Personel, Kalfa İkonları
    if (icon == Icons.groups_rounded ||
        icon == Icons.groups_outlined ||
        icon == Icons.groups_2_rounded ||
        icon == Icons.group_rounded ||
        icon == Icons.people_alt_rounded ||
        icon == Icons.diversity_3_rounded ||
        icon == LucideIcons.users) {
      return la.users;
    }
    if (icon == Icons.person_add_alt_1_rounded ||
        icon == Icons.person_add_rounded ||
        icon == Icons.group_add_rounded ||
        icon == LucideIcons.userRoundPlus ||
        icon == LucideIcons.userPlus) {
      return la.user_round_plus;
    }
    if (icon == Icons.how_to_reg_rounded ||
        icon == Icons.person_search_rounded ||
        icon == Icons.manage_accounts_rounded ||
        icon == LucideIcons.userRoundCheck ||
        icon == LucideIcons.userCheck) {
      return la.user_round_check;
    }
    if (icon == Icons.person_rounded ||
        icon == Icons.person_outline_rounded ||
        icon == Icons.account_circle_rounded ||
        icon == LucideIcons.user) {
      return la.user;
    }
    if (icon == Icons.badge_rounded ||
        icon == Icons.badge_outlined ||
        icon == Icons.contact_mail_rounded ||
        icon == LucideIcons.idCard) {
      return la.id_card;
    }

    // 3. Sözleşme, Noter, Güvenlik, Resmi Belge İkonları
    if (icon == Icons.gavel_rounded ||
        icon == Icons.approval_rounded ||
        icon == LucideIcons.stamp ||
        icon == LucideIcons.gavel) {
      return stamp;
    }
    if (icon == Icons.verified_rounded ||
        icon == Icons.verified_outlined ||
        icon == Icons.verified_user_rounded ||
        icon == Icons.verified_user_outlined ||
        icon == Icons.security_rounded ||
        icon == Icons.health_and_safety_rounded ||
        icon == Icons.health_and_safety_outlined ||
        icon == Icons.policy_rounded ||
        icon == LucideIcons.shieldCheck) {
      return la.shield_check;
    }
    if (icon == Icons.task_alt_rounded ||
        icon == Icons.check_circle_rounded ||
        icon == Icons.check_circle_outline_rounded ||
        icon == Icons.done_all_rounded ||
        icon == LucideIcons.circleCheck ||
        icon == LucideIcons.check) {
      return checkCircle;
    }
    if (icon == Icons.description_rounded ||
        icon == Icons.description_outlined ||
        icon == Icons.article_rounded ||
        icon == Icons.assignment_turned_in_rounded ||
        icon == LucideIcons.fileCheck2 ||
        icon == LucideIcons.fileCheck) {
      return la.file_check_2;
    }
    if (icon == Icons.edit_document ||
        icon == Icons.history_edu_rounded ||
        icon == Icons.history_edu_outlined ||
        icon == Icons.draw_rounded ||
        icon == Icons.edit_note_rounded ||
        icon == LucideIcons.filePenLine ||
        icon == LucideIcons.penTool) {
      return la.file_pen_line;
    }
    if (icon == Icons.assignment_rounded ||
        icon == Icons.assignment_outlined ||
        icon == Icons.fact_check_rounded ||
        icon == Icons.checklist_rounded ||
        icon == LucideIcons.clipboardCheck) {
      return la.clipboard_check;
    }
    if (icon == Icons.analytics_rounded ||
        icon == Icons.summarize_rounded ||
        icon == Icons.assessment_rounded ||
        icon == Icons.assessment_outlined ||
        icon == LucideIcons.fileChartLine) {
      return la.file_chart_line;
    }
    if (icon == Icons.fingerprint_rounded || icon == LucideIcons.fingerprint) {
      return la.fingerprint;
    }

    // 4. Finans, TL, Ödeme, Hakediş, Bütçe İkonları
    if (icon == Icons.currency_lira_rounded ||
        icon == Icons.payments_rounded ||
        icon == Icons.payments_outlined ||
        icon == Icons.attach_money_rounded ||
        icon == Icons.monetization_on_rounded ||
        icon == LucideIcons.turkishLira ||
        icon == LucideIcons.banknote) {
      return la.turkish_lira;
    }
    if (icon == Icons.account_balance_wallet_rounded ||
        icon == Icons.account_balance_wallet_outlined ||
        icon == Icons.request_quote_rounded ||
        icon == Icons.price_check_rounded ||
        icon == Icons.savings_rounded ||
        icon == LucideIcons.wallet) {
      return wallet;
    }
    if (icon == LucideIcons.handCoins) {
      return la.hand_coins;
    }
    if (icon == Icons.handshake_rounded ||
        icon == Icons.volunteer_activism_rounded ||
        icon == LucideIcons.handHeart ||
        icon == LucideIcons.handshake) {
      return la.hand_heart;
    }
    if (icon == Icons.trending_up_rounded ||
        icon == Icons.show_chart_rounded ||
        icon == LucideIcons.trendingUp) {
      return la.trending_up;
    }
    if (icon == Icons.trending_down_rounded ||
        icon == LucideIcons.trendingDown) {
      return la.trending_down;
    }

    // 5. Nakliye, İş Makinesi, Tedarik, Malzeme İkonları
    if (icon == Icons.local_shipping_rounded ||
        icon == Icons.local_shipping_outlined ||
        icon == Icons.agriculture_rounded ||
        icon == Icons.fire_truck_rounded ||
        icon == Icons.airport_shuttle_rounded ||
        icon == LucideIcons.truck ||
        icon == LucideIcons.tractor) {
      return la.truck;
    }
    if (icon == Icons.inventory_2_rounded ||
        icon == Icons.inventory_2_outlined ||
        icon == Icons.category_rounded ||
        icon == Icons.widgets_rounded ||
        icon == Icons.all_inbox_rounded ||
        icon == LucideIcons.boxes ||
        icon == LucideIcons.box ||
        icon == LucideIcons.package) {
      return la.boxes;
    }
    if (icon == Icons.layers_rounded ||
        icon == Icons.layers_clear_rounded ||
        icon == LucideIcons.layers) {
      return la.layers;
    }
    if (icon == Icons.storefront_rounded ||
        icon == Icons.storefront_outlined ||
        icon == Icons.store_mall_directory_rounded ||
        icon == Icons.add_business_rounded ||
        icon == Icons.shopping_bag_rounded ||
        icon == LucideIcons.store) {
      return store;
    }

    // 6. Acil, Elektrik, İklimlendirme, Radar, Bildirim İkonları
    if (icon == Icons.local_fire_department_rounded ||
        icon == Icons.whatshot_rounded ||
        icon == LucideIcons.flame) {
      return la.flame;
    }
    if (icon == Icons.bolt_rounded ||
        icon == Icons.flash_on_rounded ||
        icon == Icons.electrical_services_rounded ||
        icon == LucideIcons.zap ||
        icon == LucideIcons.plugZap) {
      return la.zap;
    }
    if (icon == Icons.auto_awesome_rounded ||
        icon == Icons.workspace_premium_rounded ||
        icon == Icons.stars_rounded ||
        icon == Icons.star_rounded ||
        icon == LucideIcons.sparkles ||
        icon == LucideIcons.award) {
      return la.sparkles;
    }
    if (icon == Icons.radar_rounded ||
        icon == Icons.sensors_rounded ||
        icon == Icons.wifi_tethering_rounded ||
        icon == LucideIcons.radio ||
        icon == LucideIcons.radioTower) {
      return la.radio;
    }
    if (icon == Icons.notifications_rounded ||
        icon == Icons.notifications_active_rounded ||
        icon == Icons.notifications_active_outlined ||
        icon == Icons.notifications_none_rounded ||
        icon == LucideIcons.bell ||
        icon == LucideIcons.bellRing) {
      return bell;
    }

    // 7. Navigasyon, Arama, Filtre, Konum, Saat, İletişim İkonları
    if (icon == Icons.dashboard_rounded ||
        icon == Icons.dashboard_outlined ||
        icon == Icons.home_rounded ||
        icon == Icons.home_outlined ||
        icon == Icons.home_work_rounded ||
        icon == Icons.home_work_outlined ||
        icon == LucideIcons.house ||
        icon == LucideIcons.layoutDashboard) {
      return house;
    }
    if (icon == Icons.search_rounded ||
        icon == Icons.manage_search_rounded ||
        icon == LucideIcons.search) {
      return la.search;
    }
    if (icon == Icons.tune_rounded ||
        icon == Icons.filter_list_rounded ||
        icon == Icons.filter_alt_rounded ||
        icon == LucideIcons.slidersHorizontal) {
      return la.sliders_horizontal;
    }
    if (icon == Icons.location_on_rounded ||
        icon == Icons.location_on_outlined ||
        icon == Icons.place_rounded ||
        icon == Icons.pin_drop_rounded ||
        icon == Icons.my_location_rounded ||
        icon == LucideIcons.mapPin ||
        icon == LucideIcons.mapPinCheck) {
      return la.map_pin_check;
    }
    if (icon == Icons.calendar_today_rounded ||
        icon == Icons.calendar_month_rounded ||
        icon == Icons.event_available_rounded ||
        icon == Icons.date_range_rounded ||
        icon == LucideIcons.calendarCheck2 ||
        icon == LucideIcons.calendarDays) {
      return la.calendar_check_2;
    }
    if (icon == Icons.access_time_rounded ||
        icon == Icons.access_time_filled_rounded ||
        icon == Icons.schedule_rounded ||
        icon == Icons.history_rounded ||
        icon == LucideIcons.clock) {
      return la.clock;
    }
    if (icon == Icons.timer_rounded ||
        icon == Icons.av_timer_rounded ||
        icon == Icons.hourglass_top_rounded ||
        icon == Icons.timer_off_rounded ||
        icon == LucideIcons.timer ||
        icon == LucideIcons.alarmClock) {
      return la.timer;
    }
    if (icon == Icons.phone_rounded ||
        icon == Icons.call_rounded ||
        icon == Icons.phone_in_talk_rounded ||
        icon == LucideIcons.phone ||
        icon == LucideIcons.phoneCall) {
      return phoneCall;
    }
    if (icon == Icons.chat_bubble_rounded ||
        icon == Icons.chat_rounded ||
        icon == Icons.forum_rounded ||
        icon == Icons.sms_rounded ||
        icon == LucideIcons.messageCircle ||
        icon == LucideIcons.messageCircleMore) {
      return la.message_circle_more;
    }
    if (icon == Icons.favorite_rounded ||
        icon == Icons.favorite_border_rounded ||
        icon == LucideIcons.heart) {
      return heart;
    }
    if (icon == Icons.add_rounded ||
        icon == Icons.add_circle_outline_rounded ||
        icon == Icons.add_circle_rounded ||
        icon == LucideIcons.plus) {
      return la.plus;
    }
    if (icon == Icons.refresh_rounded ||
        icon == Icons.sync_rounded ||
        icon == Icons.autorenew_rounded ||
        icon == LucideIcons.refreshCw) {
      return la.refresh_cw;
    }
    if (icon == Icons.settings_rounded ||
        icon == Icons.miscellaneous_services_rounded ||
        icon == LucideIcons.settings ||
        icon == LucideIcons.cog) {
      return la.settings;
    }
    if (icon == Icons.folder_rounded ||
        icon == Icons.folder_special_rounded ||
        icon == Icons.work_rounded ||
        icon == Icons.business_center_rounded ||
        icon == LucideIcons.folderKanban ||
        icon == LucideIcons.briefcaseBusiness) {
      return la.folder_kanban;
    }
    if (icon == Icons.speed_rounded || icon == LucideIcons.gauge) {
      return la.gauge;
    }
    if (icon == Icons.smart_toy_rounded || icon == LucideIcons.bot) {
      return la.bot_message_square;
    }
    if (icon == Icons.menu_rounded || icon == LucideIcons.menu) {
      return la.menu;
    }
    if (icon == Icons.help_outline_rounded ||
        icon == Icons.help_rounded ||
        icon == LucideIcons.circleHelp) {
      return la.circle_help;
    }
    if (icon == Icons.lock_outline_rounded ||
        icon == Icons.lock_rounded ||
        icon == LucideIcons.lock) {
      return la.lock;
    }
    if (icon == Icons.close_rounded || icon == LucideIcons.x) {
      return la.x;
    }

    return null;
  }
}

/// Uygulama genelinde tüm ikonları `flutter_lucide_animated` (lucide-animated.com /
/// pqoqubbw/icons) SVG çizim & keyframe animasyonları + `flutter_animate`
/// mikro-hareketleriyle canlandıran akıllı, performans dostu ve sıfır taşma
/// (overflow-safe) garantili animasyonlu ikon bileşeni.
class SahaAnimasyonluIkon extends StatefulWidget {
  final IconData icon;
  final la.LucideAnimatedIconData? lucideData;
  final double size;
  final Color? color;
  final SahaIkonHareketTipi hareketTipi;
  final bool pariltiAktif;
  final String? lottieAsset;
  final Duration? gecikme;
  final bool surekliAnimasyon;
  final bool acilisAnimasyonu;
  final bool dokunmaYakalasin;

  const SahaAnimasyonluIkon({
    super.key,
    required this.icon,
    this.lucideData,
    this.size = 20,
    this.color,
    this.hareketTipi = SahaIkonHareketTipi.otomatik,
    this.pariltiAktif = true,
    this.lottieAsset,
    this.gecikme,
    this.surekliAnimasyon = true,
    this.acilisAnimasyonu = true,
    this.dokunmaYakalasin = false,
  });

  /// İkonun kod noktasına ve semantiğine göre en uygun hareketi otomatik seçer
  static SahaIkonHareketTipi hareketBelirle(IconData icon) {
    final code = icon.codePoint;
    if (icon == Icons.local_fire_department_rounded ||
        icon == Icons.bolt_rounded ||
        icon == Icons.flash_on_rounded ||
        icon == Icons.notifications_active_rounded ||
        icon == Icons.warning_amber_rounded ||
        icon == LucideIcons.flame ||
        icon == LucideIcons.zap ||
        icon == LucideIcons.bellRing) {
      return SahaIkonHareketTipi.acilTitreme;
    }
    if (icon == Icons.verified_rounded ||
        icon == Icons.verified_user_rounded ||
        icon == Icons.gavel_rounded ||
        icon == Icons.workspace_premium_rounded ||
        icon == Icons.health_and_safety_rounded ||
        icon == Icons.description_rounded ||
        icon == LucideIcons.stamp ||
        icon == LucideIcons.shieldCheck ||
        icon == LucideIcons.award ||
        icon == LucideIcons.fileCheck2) {
      return SahaIkonHareketTipi.muhurParilti;
    }
    if (icon == Icons.radar_rounded ||
        icon == Icons.sensors_rounded ||
        icon == Icons.wifi_tethering_rounded ||
        icon == Icons.my_location_rounded ||
        icon == LucideIcons.radio ||
        icon == LucideIcons.radar) {
      return SahaIkonHareketTipi.radarDalga;
    }
    if (icon == Icons.sync_rounded ||
        icon == Icons.settings_rounded ||
        icon == Icons.autorenew_rounded ||
        icon == LucideIcons.refreshCw ||
        icon == LucideIcons.cog) {
      return SahaIkonHareketTipi.donen;
    }
    if (icon == Icons.carpenter_rounded ||
        icon == Icons.hardware_rounded ||
        icon == Icons.handyman_rounded ||
        icon == Icons.format_paint_rounded ||
        icon == Icons.brush_rounded ||
        icon == Icons.build_rounded ||
        icon == LucideIcons.hammer ||
        icon == LucideIcons.wrench ||
        icon == LucideIcons.paintRoller ||
        icon == LucideIcons.pickaxe) {
      return SahaIkonHareketTipi.cekicVurus;
    }
    if (icon == Icons.agriculture_rounded ||
        icon == Icons.local_shipping_rounded ||
        icon == Icons.precision_manufacturing_rounded ||
        icon == LucideIcons.truck ||
        icon == LucideIcons.tractor) {
      return SahaIkonHareketTipi.salinan;
    }
    if (icon == Icons.groups_rounded ||
        icon == Icons.engineering_rounded ||
        icon == Icons.person_add_alt_1_rounded ||
        icon == Icons.location_on_rounded ||
        icon == LucideIcons.hardHat ||
        icon == LucideIcons.users ||
        icon == LucideIcons.mapPin) {
      return SahaIkonHareketTipi.ziplayan;
    }
    final mod = code % 3;
    if (mod == 0) return SahaIkonHareketTipi.nefesAlan;
    if (mod == 1) return SahaIkonHareketTipi.ziplayan;
    return SahaIkonHareketTipi.salinan;
  }

  @override
  State<SahaAnimasyonluIkon> createState() => _SahaAnimasyonluIkonState();
}

class _SahaAnimasyonluIkonState extends State<SahaAnimasyonluIkon> {
  final la.LucideAnimatedIconController _lucideController =
      la.LucideAnimatedIconController();
  Timer? _baslangicTimer;

  la.LucideAnimatedIconData? get _cozulenLucideData =>
      widget.lucideData ?? SahaLucideIkonSeti.eslestir(widget.icon);

  @override
  void initState() {
    super.initState();
    if (widget.acilisAnimasyonu && widget.surekliAnimasyon) {
      _planlaTekSeferlikAcilisAnimasyonu();
    }
  }

  @override
  void didUpdateWidget(covariant SahaAnimasyonluIkon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.acilisAnimasyonu &&
        widget.surekliAnimasyon &&
        (oldWidget.icon != widget.icon ||
            oldWidget.lucideData != widget.lucideData)) {
      _lucideController.animate();
    }
  }

  void _planlaTekSeferlikAcilisAnimasyonu() {
    if (_cozulenLucideData == null) return;
    final staggerMs = 60 + ((widget.icon.codePoint % 5) * 45);
    _baslangicTimer = Timer(Duration(milliseconds: staggerMs), () {
      if (!mounted) return;
      // Ekran açılınca yalnızca BİR KERE SVG çizim animasyonunu oynatır ve durur
      _lucideController.animate();
    });
  }

  @override
  void dispose() {
    _baslangicTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool perfModu = PerformanceProvider.of(context);
    final effectiveColor =
        widget.color ?? IconTheme.of(context).color ?? Colors.teal;
    final lucideIcon = _cozulenLucideData;

    Widget baseIcon;
    if (lucideIcon != null && !perfModu) {
      baseIcon = IgnorePointer(
        ignoring: !widget.dokunmaYakalasin,
        child: la.LucideAnimatedIcon(
          icon: lucideIcon,
          size: widget.size,
          color: effectiveColor,
          strokeWidth: widget.size <= 15 ? 2.2 : 2.0,
          controller: _lucideController,
          trigger: la.AnimationTrigger.onTap,
        ),
      );
    } else {
      baseIcon = Icon(widget.icon, size: widget.size, color: effectiveColor);
    }

    if (widget.lottieAsset != null && !perfModu) {
      baseIcon = IgnorePointer(
        ignoring: !widget.dokunmaYakalasin,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            SizedBox(
              width: widget.size * 1.45,
              height: widget.size * 1.45,
              child: Lottie.asset(
                widget.lottieAsset!,
                repeat: false,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            baseIcon,
          ],
        ),
      );
    }

    if (perfModu || !widget.acilisAnimasyonu || !widget.surekliAnimasyon) {
      return baseIcon;
    }

    final delay = widget.gecikme ?? Duration.zero;

    // Ekran açıldığında yalnızca BİR KERE çalışan, sağa-sola dönmeyen (rotation-free)
    // yaylı ölçeklenme (spring scale-in) + yumuşak belirme (fade-in) + tek seferlik cam parıltısı
    var anim = baseIcon
        .animate(delay: delay)
        .fadeIn(duration: 320.ms, curve: Curves.easeOutCubic)
        .scaleXY(
          begin: 0.82,
          end: 1.0,
          duration: 420.ms,
          curve: Curves.easeOutBack,
        );

    if (widget.pariltiAktif) {
      anim = anim.shimmer(
        delay: 180.ms,
        duration: 650.ms,
        color: Colors.white.withValues(alpha: 0.38),
      );
    }

    return anim;
  }
}

/// Canlı Pazar / Aktif Şantiye / Acil Durum için Lottie destekli Canlı Radar Rozeti
class SahaCanliRadarRozeti extends StatelessWidget {
  final String etiket;
  final Color renk;
  final IconData? ikon;
  final bool kompakt;

  const SahaCanliRadarRozeti({
    super.key,
    required this.etiket,
    this.renk = const Color(0xFF10B981),
    this.ikon,
    this.kompakt = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: kompakt ? 7 : 9,
        vertical: kompakt ? 3 : 4.5,
      ),
      decoration: BoxDecoration(
        color: renk.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: renk.withValues(alpha: isDark ? 0.45 : 0.35),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: kompakt ? 13 : 16,
            height: kompakt ? 13 : 16,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Lottie.asset(
                  'assets/lottie/canli_radar.json',
                  repeat: false,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
                Container(
                  width: kompakt ? 6 : 7,
                  height: kompakt ? 6 : 7,
                  decoration: BoxDecoration(
                    color: renk,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: renk.withValues(alpha: 0.65),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          if (ikon != null) ...[
            SahaAnimasyonluIkon(
              icon: ikon!,
              size: kompakt ? 11.5 : 13,
              color: renk,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              etiket,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: kompakt ? 10 : 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.1,
                color: renk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Noter Onaylı Sözleşme / Kurumsal Güvence / Resmi Taahhüt Rozeti (Lottie + Lucide Stamp)
class SahaNoterMuhurRozeti extends StatelessWidget {
  final String etiket;
  final bool kompakt;

  const SahaNoterMuhurRozeti({
    super.key,
    this.etiket = 'Noter Sözleşmesine Uygun',
    this.kompakt = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const altinRenk = Color(0xFFD97706);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: kompakt ? 7 : 10,
        vertical: kompakt ? 3 : 5,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            altinRenk.withValues(alpha: isDark ? 0.24 : 0.14),
            const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.14 : 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: altinRenk.withValues(alpha: isDark ? 0.50 : 0.35),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SahaAnimasyonluIkon(
            icon: LucideIcons.stamp,
            lucideData: SahaLucideIkonSeti.stamp,
            size: kompakt ? 12 : 14,
            color: isDark ? const Color(0xFFFBBF24) : altinRenk,
            hareketTipi: SahaIkonHareketTipi.muhurParilti,
            lottieAsset: 'assets/lottie/sozlesme_onay.json',
          ),
          const SizedBox(width: 4.5),
          Flexible(
            child: Text(
              etiket,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: kompakt ? 10 : 11.5,
                fontWeight: FontWeight.w800,
                color: isDark ? const Color(0xFFFBBF24) : altinRenk,
              ),
            ),
          ),
        ],
      ),
    ).animate().shimmer(
      delay: 250.ms,
      duration: 900.ms,
      color: Colors.amberAccent.withValues(alpha: 0.28),
    );
  }
}

/// Liste ve Grid kartları için kademeli (staggered) Liquid Glass giriş animasyonu
class SahaKartGirisAnimasyonu extends StatelessWidget {
  final Widget child;
  final int index;

  const SahaKartGirisAnimasyonu({
    super.key,
    required this.child,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    if (PerformanceProvider.of(context)) {
      return child;
    }
    final delayMs = (index.clamp(0, 8) * 45);
    return child
        .animate(delay: Duration(milliseconds: delayMs))
        .fadeIn(duration: 320.ms, curve: Curves.easeOutCubic)
        .slideY(
          begin: 0.06,
          end: 0,
          duration: 340.ms,
          curve: Curves.easeOutCubic,
        )
        .scaleXY(
          begin: 0.98,
          end: 1.0,
          duration: 320.ms,
          curve: Curves.easeOutCubic,
        );
  }
}

/// Etkileşimli ve patlama/sıçrama animasyonlu Favori (Kalp) Butonu
class SahaFavoriKalpButonu extends StatelessWidget {
  final bool favoriMi;
  final VoidCallback onTap;
  final double size;

  const SahaFavoriKalpButonu({
    super.key,
    required this.favoriMi,
    required this.onTap,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final renk =
        favoriMi
            ? const Color(0xFFEF4444)
            : (isDark ? Colors.white60 : const Color(0xFF64748B));

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutBack,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color:
              favoriMi
                  ? const Color(
                    0xFFEF4444,
                  ).withValues(alpha: isDark ? 0.22 : 0.12)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.black.withValues(alpha: 0.04)),
          shape: BoxShape.circle,
          border: Border.all(
            color:
                favoriMi
                    ? const Color(0xFFEF4444).withValues(alpha: 0.45)
                    : Colors.transparent,
            width: 1,
          ),
        ),
        child:
            favoriMi
                ? SahaAnimasyonluIkon(
                      key: const ValueKey('fav_active'),
                      icon: Icons.favorite_rounded,
                      lucideData: SahaLucideIkonSeti.heart,
                      size: size,
                      color: renk,
                      lottieAsset: 'assets/lottie/basari_onay.json',
                    )
                    .animate()
                    .scaleXY(
                      begin: 0.6,
                      end: 1.18,
                      duration: 220.ms,
                      curve: Curves.easeOutBack,
                    )
                    .then()
                    .scaleXY(begin: 1.18, end: 1.0, duration: 140.ms)
                : SahaAnimasyonluIkon(
                  key: const ValueKey('fav_inactive'),
                  icon: LucideIcons.heart,
                  lucideData: SahaLucideIkonSeti.heart,
                  size: size,
                  color: renk,
                  pariltiAktif: false,
                ),
      ),
    );
  }
}
