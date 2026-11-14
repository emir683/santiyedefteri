import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class Formatlayici {
  static String yap(double tutar) {
    // 1. Adım: Sadece sayıyı Türkçe formatına (1.000,00) çevir
    // #,##0.00 deseni: Binlik ayırıcı kullan ve her zaman 2 kuruş hanesi göster demektir.
    final format = NumberFormat("#,##0.00", "tr_TR");

    // 2. Adım: Sonuna manuel olarak " TL" ekle
    return "${format.format(tutar)} TL";
  }

  static double parse(String text) {
    return tryParse(text) ?? 0;
  }

  /// Türkçe basamak noktalı ve virgüllü metni (örn. "1.500,50" veya "1.500") double'a çevirir.
  static double? tryParse(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    // Hem "1.500,50" hem de ham "1500.50" gibi değerleri güvenle ayrıştır
    final hasComma = trimmed.contains(',');
    String clean;
    if (hasComma) {
      clean = trimmed.replaceAll('.', '').replaceAll(',', '.');
    } else {
      // Birden fazla nokta varsa kesin binlik ayracıdır (1.500.000)
      // Tek nokta ve sonrasında tam 3 hane varsa binlik ayracıdır (1.500 -> 1500)
      final dotCount = '.'.allMatches(trimmed).length;
      if (dotCount > 1) {
        clean = trimmed.replaceAll('.', '');
      } else if (dotCount == 1) {
        final parts = trimmed.split('.');
        if (parts.length == 2 && parts[1].length == 3) {
          clean = trimmed.replaceAll('.', '');
        } else {
          clean = trimmed;
        }
      } else {
        clean = trimmed;
      }
    }
    clean = clean.replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(clean);
  }

  /// Türkçe basamak noktalı metni (örn. "1.500") int'e çevirir.
  static int? intTryParse(String text) {
    final parsed = tryParse(text);
    return parsed?.round();
  }

  /// Başlangıç değerini input alanına basamak noktalı şekilde yazar (örn. 1500.0 -> "1.500").
  static String inputMetni(num? deger, {int maxOndalik = 2}) {
    if (deger == null || deger == 0) return '';
    if (deger is int || deger == deger.roundToDouble()) {
      return NumberFormat('#,##0', 'tr_TR').format(deger.round());
    }
    final formatted = deger.toStringAsFixed(maxOndalik);
    final parts = formatted.split('.');
    final intPart = NumberFormat('#,##0', 'tr_TR').format(int.parse(parts[0]));
    final decPart = parts.length > 1 ? parts[1].replaceAll(RegExp(r'0+$'), '') : '';
    if (decPart.isEmpty) return intPart;
    return '$intPart,$decPart';
  }
}

/// TextField / TextFormField'larda kullanıcı yazarken anlık binlik basamak noktası
/// (örn: 1500 -> 1.500, ondalık izinliyse 1500,50 -> 1.500,50) ekleyen input formatter.
class SayiFormatlayici extends TextInputFormatter {
  final bool ondalikIzinli;
  final int maxOndalik;

  const SayiFormatlayici({
    this.ondalikIzinli = true,
    this.maxOndalik = 2,
  });

  static String _binlikEkle(String rakamlar) {
    if (rakamlar.isEmpty) return '';
    // Baştaki gereksiz sıfırları temizle ("007" -> "7", "0" -> "0")
    final temiz = rakamlar.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final buffer = StringBuffer();
    int sayac = 0;
    for (int i = temiz.length - 1; i >= 0; i--) {
      buffer.write(temiz[i]);
      sayac++;
      if (sayac % 3 == 0 && i != 0) {
        buffer.write('.');
      }
    }
    return buffer.toString().split('').reversed.join();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final rawText = newValue.text;
    if (rawText.isEmpty) {
      return const TextEditingValue(text: '');
    }

    // İmlecin solundaki anlamlı karakter (rakam veya ondalık virgülü) sayısını hesapla
    int imlec = newValue.selection.end.clamp(0, rawText.length);
    String solParca = rawText.substring(0, imlec);

    // Kullanıcı ondalıklı alanda klavyeden '.' bastıysa (ve henüz ',' yoksa) bunu ',' olarak algıla
    String normalizeText = rawText;
    if (ondalikIzinli &&
        !oldValue.text.contains(',') &&
        rawText.length == oldValue.text.length + 1) {
      // Yeni eklenen karakterin '.' olup olmadığını kontrol et
      int diffIndex = -1;
      for (int i = 0; i < oldValue.text.length; i++) {
        if (rawText[i] != oldValue.text[i]) {
          diffIndex = i;
          break;
        }
      }
      if (diffIndex == -1) diffIndex = rawText.length - 1;
      if (rawText[diffIndex] == '.') {
        normalizeText =
            '${rawText.substring(0, diffIndex)},${rawText.substring(diffIndex + 1)}';
        if (diffIndex < imlec) {
          solParca =
              '${solParca.substring(0, diffIndex)},${solParca.substring(diffIndex + 1)}';
        }
      }
    }

    // Yalnızca rakamları (ve izinliyse ilk virgülü) koru
    String temiz;
    if (ondalikIzinli) {
      final onlyValid = normalizeText.replaceAll(RegExp(r'[^0-9,]'), '');
      final firstComma = onlyValid.indexOf(',');
      if (firstComma != -1) {
        final tam = onlyValid.substring(0, firstComma).replaceAll(',', '');
        var kesir = onlyValid.substring(firstComma + 1).replaceAll(',', '');
        if (kesir.length > maxOndalik) {
          kesir = kesir.substring(0, maxOndalik);
        }
        temiz = '${tam.isEmpty ? "0" : tam},$kesir';
      } else {
        temiz = onlyValid;
      }
    } else {
      temiz = normalizeText.replaceAll(RegExp(r'[^0-9]'), '');
    }

    if (temiz.isEmpty) {
      return const TextEditingValue(text: '');
    }

    final parts = temiz.split(',');
    final formattedTam = _binlikEkle(parts[0]);
    final formattedText =
        parts.length > 1 ? '$formattedTam,${parts[1]}' : formattedTam;

    // İmlecin solundaki anlamlı karakter sayısına göre yeni imleç konumunu bul
    final solAnlamli = solParca.replaceAll(
      ondalikIzinli ? RegExp(r'[^0-9,]') : RegExp(r'[^0-9]'),
      '',
    ).length;

    int yeniImlec = 0;
    int gorulenAnlamli = 0;
    for (int i = 0; i < formattedText.length; i++) {
      if (gorulenAnlamli >= solAnlamli) break;
      final ch = formattedText[i];
      if (ch != '.') {
        gorulenAnlamli++;
      }
      yeniImlec = i + 1;
    }

    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(
        offset: yeniImlec.clamp(0, formattedText.length),
      ),
    );
  }
}

class FormatYardimcisi {
  static String paraFormatla(double tutar) => Formatlayici.yap(tutar);
  static String tarihFormatla(DateTime tarih) =>
      DateFormat('dd.MM.yyyy').format(tarih);
}
