class HomeWidgetService {
  HomeWidgetService._();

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
  }) async {}
}
