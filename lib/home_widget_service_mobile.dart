import 'dart:io';

import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

class HomeWidgetService {
  HomeWidgetService._();

  static const String iosAppGroupId = 'group.com.emrcore.santiyepuantajdefteri';
  static const String _androidPackage = 'com.emircf.santiyepuantaj';

  static const List<String> _androidProviders = [
    'KontrolMerkeziWidgetProvider',
    'HizliAraclarWidgetProvider',
    'GunlukRaporWidgetProvider',
    'AySonuWidgetProvider',
    'CadWidgetProvider',
  ];

  static const List<String> _iosWidgetKinds = [
    'KontrolMerkeziWidget',
    'HizliAraclarWidget',
    'GunlukRaporWidget',
    'AySonuWidget',
    'CadWidget',
  ];

  static bool _iosGroupInitialized = false;

  static Future<void> _ensureIosAppGroup() async {
    if (!Platform.isIOS || _iosGroupInitialized) return;
    try {
      await HomeWidget.setAppGroupId(iosAppGroupId);
      _iosGroupInitialized = true;
    } catch (_) {}
  }

  static Future<void> syncMonthSummary({
    required String ekipAdi,
    required DateTime tarih,
    required int raporGirilenGun,
    required int calisanSayisi,
    required int santiyeSayisi,
    required double odemeToplami,
    required double toplamMasraf,
    required bool finansalErisim,
    required bool privacyHidden,
    int bugunRaporSayisi = 0,
    String primaryHex = '#0F7C86',
    String secondaryHex = '#14B8A6',
  }) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;

    await _ensureIosAppGroup();

    final now = DateTime.now();
    final monthLabel = DateFormat.yMMMM('tr_TR').format(tarih);
    final todayLabel = DateFormat('d MMMM EEEE', 'tr_TR').format(now);
    final updatedAt = DateFormat('HH:mm').format(now);
    final paraFormatter = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: 'TL',
      decimalDigits: 0,
    );

    final odemeText =
        finansalErisim && !privacyHidden
            ? paraFormatter.format(odemeToplami)
            : 'Kilitli';
    final masrafText =
        finansalErisim && !privacyHidden
            ? paraFormatter.format(toplamMasraf)
            : 'Kilitli';

    await Future.wait([
      HomeWidget.saveWidgetData<String>('km_team_name', ekipAdi),
      HomeWidget.saveWidgetData<String>('km_month_label', monthLabel),
      HomeWidget.saveWidgetData<String>('km_today_label', todayLabel),
      HomeWidget.saveWidgetData<String>('km_updated_at', updatedAt),
      HomeWidget.saveWidgetData<int>('km_report_days', raporGirilenGun),
      HomeWidget.saveWidgetData<int>('km_today_reported', bugunRaporSayisi),
      HomeWidget.saveWidgetData<int>('km_worker_count', calisanSayisi),
      HomeWidget.saveWidgetData<int>('km_site_count', santiyeSayisi),
      HomeWidget.saveWidgetData<String>('km_payment_total', odemeText),
      HomeWidget.saveWidgetData<String>('km_expense_total', masrafText),
      HomeWidget.saveWidgetData<bool>('km_finance_visible', finansalErisim),
      HomeWidget.saveWidgetData<String>('km_primary_hex', primaryHex),
      HomeWidget.saveWidgetData<String>('km_secondary_hex', secondaryHex),
    ]);

    if (Platform.isAndroid) {
      for (final provider in _androidProviders) {
        try {
          await HomeWidget.updateWidget(
            name: provider,
            qualifiedAndroidName: '$_androidPackage.$provider',
          );
        } catch (_) {}
      }
    } else if (Platform.isIOS) {
      for (final kind in _iosWidgetKinds) {
        try {
          await HomeWidget.updateWidget(iOSName: kind);
        } catch (_) {}
      }
    }
  }
}
