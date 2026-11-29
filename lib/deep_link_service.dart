import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:app_links/app_links.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'ay_sonu_rapor_ekrani.dart';
import 'dwg_goruntuleyici_ekrani.dart';
import 'gunluk_rapor_ekrani.dart';
import 'isci_ekrani.dart';
import 'join_team_page.dart';
import 'models/kullanici_saha_profili.dart';
import 'santiye_ekrani.dart';
import 'widgets/pazar_ilan_detay_sayfasi.dart';
import 'widgets/qr_islemleri_widgets.dart';

class TeamInvitePayload {
  const TeamInvitePayload({
    required this.ekipAdi,
    this.ekipId,
    this.sifre,
  });

  final String ekipAdi;
  final String? ekipId;
  final String? sifre;
}

class DeepLinkService {
  DeepLinkService._();

  static final DeepLinkService instance = DeepLinkService._();

  final AppLinks _appLinks = AppLinks();
  final StreamController<TeamInvitePayload?> _inviteController =
      StreamController<TeamInvitePayload?>.broadcast();

  StreamSubscription<Uri>? _linkSubscription;
  TeamInvitePayload? _pendingInvite;
  String? _pendingWidgetRoute;
  GlobalKey<NavigatorState>? _navigatorKey;
  bool _initialized = false;
  bool _isPresentingJoinPage = false;
  bool _isPresentingQuickReport = false;

  Stream<TeamInvitePayload?> get inviteStream => _inviteController.stream;

  TeamInvitePayload? get pendingInvite => _pendingInvite;

  Future<void> initialize({
    required GlobalKey<NavigatorState> navigatorKey,
  }) async {
    if (_initialized) return;
    _initialized = true;
    _navigatorKey = navigatorKey;

    try {
      final Uri? initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        await _processUri(initialUri);
      }
    } catch (_) {
      // Ignore initial deep-link failures.
    }

    _linkSubscription = _appLinks.uriLinkStream.listen((Uri uri) async {
      await _processUri(uri);
    });
  }

  Future<void> dispose() async {
    await _linkSubscription?.cancel();
    await _inviteController.close();
  }

  Future<void> _processUri(Uri uri) async {
    final bool isWidgetLink =
        uri.scheme == 'santiyeapp' && uri.host == 'widget';

    if (isWidgetLink) {
      final path = uri.path.isEmpty ? '/quick-report' : uri.path;
      _pendingWidgetRoute = path;
      _openQuickReportIfPossible();
      return;
    }

    final bool isIlanLink =
        (uri.scheme == 'https' &&
            uri.host == 'emrcore.com' &&
            uri.path == '/ilan') ||
        (uri.scheme == 'santiyeapp' && uri.host == 'ilan');

    if (isIlanLink) {
      final ilanId = (uri.queryParameters['id'] ?? '').trim();
      final ownerUid = (uri.queryParameters['uid'] ?? '').trim();
      if (ilanId.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _openPazarIlanDetay(ilanId: ilanId, ownerUid: ownerUid);
        });
      }
      return;
    }

    final bool isProfileLink =
        (uri.scheme == 'https' &&
            uri.host == 'emrcore.com' &&
            uri.path == '/profil') ||
        (uri.scheme == 'santiyeapp' && uri.host == 'profil');

    if (isProfileLink) {
      final uid = (uri.queryParameters['uid'] ?? uri.queryParameters['id'] ?? '').trim();
      final uname = (uri.queryParameters['u'] ?? uri.queryParameters['username'] ?? '').trim();
      if (uid.isNotEmpty || uname.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _navigatorKey?.currentContext;
          if (ctx != null && ctx.mounted) {
            KullaniciProfilOnizlemeSheet.goster(
              context: ctx,
              uid: uid.isEmpty ? null : uid,
              username: uname.isEmpty ? null : uname,
            );
          }
        });
      }
      return;
    }

    final bool isJoinLink =
        (uri.scheme == 'https' &&
            uri.host == 'emrcore.com' &&
            uri.path == '/katil') ||
        (uri.scheme == 'santiyeapp' && uri.host == 'katil');

    if (!isJoinLink) return;

    final String ekipAdi = uri.queryParameters['ad']?.trim() ?? '';
    final String ekipId =
        (uri.queryParameters['id'] ?? uri.queryParameters['ekipId'] ?? '')
            .trim();
    final String sifre = uri.queryParameters['sifre']?.trim() ?? '';

    if (ekipAdi.isEmpty || (ekipId.isEmpty && sifre.isEmpty)) return;

    _pendingInvite = TeamInvitePayload(
      ekipAdi: ekipAdi,
      ekipId: ekipId.isEmpty ? null : ekipId,
      sifre: sifre.isEmpty ? null : sifre,
    );
    _inviteController.add(_pendingInvite);
    _openJoinPageIfPossible();
  }

  void tryPresentPendingInvite() {
    _openJoinPageIfPossible();
    _openQuickReportIfPossible();
  }

  void _openJoinPageIfPossible() {
    final navigator = _navigatorKey?.currentState;
    final invite = _pendingInvite;
    final user = FirebaseAuth.instance.currentUser;

    if (navigator == null || invite == null || user == null) return;
    if (_isPresentingJoinPage) return;

    _isPresentingJoinPage = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = _navigatorKey?.currentState;
      final activeInvite = _pendingInvite;
      if (nav == null || activeInvite == null) {
        _isPresentingJoinPage = false;
        return;
      }

      nav
          .push(
            MaterialPageRoute(
              builder:
                  (_) => JoinTeamPage(
                    ekipAdi: activeInvite.ekipAdi,
                    ekipId: activeInvite.ekipId,
                    sifre: activeInvite.sifre,
                  ),
            ),
          )
          .whenComplete(() async {
            if (_isSameInvite(_pendingInvite, activeInvite)) {
              await clearInvite();
            }
            _isPresentingJoinPage = false;
          });
    });
  }

  void _openQuickReportIfPossible() {
    final navigator = _navigatorKey?.currentState;
    final user = FirebaseAuth.instance.currentUser;

    if (_pendingWidgetRoute == null || navigator == null || user == null) return;
    if (_isPresentingQuickReport) return;

    _isPresentingQuickReport = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _presentQuickReport(user);
    });
  }

  Future<void> _presentQuickReport(User user) async {
    try {
      final snapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
      final teamId = (snapshot.data()?['teamId'] as String?)?.trim();
      final nav = _navigatorKey?.currentState;

      if (nav == null || teamId == null || teamId.isEmpty) {
        return;
      }

      final route = _pendingWidgetRoute ?? '/quick-report';
      _pendingWidgetRoute = null;

      Widget targetPage;
      switch (route) {
        case '/cad':
          targetPage = const DwgGoruntuleyiciEkrani();
          break;
        case '/month-summary':
          targetPage = AySonuRaporEkrani(teamId: teamId);
          break;
        case '/workers':
          targetPage = IsciEkrani(teamId: teamId);
          break;
        case '/sites':
          targetPage = SantiyeEkrani(teamId: teamId);
          break;
        case '/quick-report':
        default:
          targetPage = GunlukRaporEkrani(teamId: teamId);
          break;
      }

      await nav.push(MaterialPageRoute(builder: (_) => targetPage));
    } finally {
      _isPresentingQuickReport = false;
    }
  }

  Future<void> _openPazarIlanDetay({
    required String ilanId,
    required String ownerUid,
  }) async {
    final nav = _navigatorKey?.currentState;
    if (nav == null) return;

    SantiyePazarIlani? bulunanIlan;
    try {
      if (ownerUid.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(ownerUid)
            .get();
        final rawList = doc.data()?['pazarIlanlari'] as List? ?? const [];
        for (final item in rawList) {
          if (item is Map) {
            final parsed = SantiyePazarIlani.fromMap(
              Map<String, dynamic>.from(item),
            );
            if (parsed.id == ilanId) {
              bulunanIlan = parsed;
              break;
            }
          }
        }
      }
      if (bulunanIlan == null) {
        final usersSnap =
            await FirebaseFirestore.instance.collection('users').limit(150).get();
        for (final uDoc in usersSnap.docs) {
          final rawList = uDoc.data()['pazarIlanlari'] as List? ?? const [];
          for (final item in rawList) {
            if (item is Map) {
              final parsed = SantiyePazarIlani.fromMap(
                Map<String, dynamic>.from(item),
              );
              if (parsed.id == ilanId) {
                bulunanIlan = parsed;
                break;
              }
            }
          }
          if (bulunanIlan != null) break;
        }
      }
    } catch (_) {}

    final currentNav = _navigatorKey?.currentState;
    if (currentNav == null) return;

    if (bulunanIlan == null) {
      final ctx = _navigatorKey?.currentContext;
      if (ctx != null && ctx.mounted) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
          const SnackBar(
            content: Text('Paylaşılan ilan bulunamadı veya yayından kaldırılmış.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final ilan = bulunanIlan;
    await currentNav.push(
      MaterialPageRoute(
        builder: (_) => PazarIlanDetaySayfasi(
          ilan: ilan,
          benimIlanim: ilan.olusturanUid == currentUid,
          initialFavori: false,
          mevcutAnlasmaVar: false,
          onFavoriToggle: (_) {},
        ),
      ),
    );
  }

  Future<TeamInvitePayload?> consumeInvite() async {
    final TeamInvitePayload? invite = _pendingInvite;
    if (invite == null) return null;

    _pendingInvite = null;
    _inviteController.add(null);
    return invite;
  }

  Future<void> clearInvite() async {
    _pendingInvite = null;
    _inviteController.add(null);
  }

  bool _isSameInvite(TeamInvitePayload? left, TeamInvitePayload? right) {
    if (left == null || right == null) return false;
    return left.ekipAdi == right.ekipAdi &&
        left.ekipId == right.ekipId &&
        left.sifre == right.sifre;
  }
}
