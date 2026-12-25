import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/gold_rates.dart';
import '../data/bill_repository.dart';
import '../models/bill.dart';

typedef GoldRateSnapshot = PakistanRates;

class SyncSummary {
  const SyncSummary({required this.uploaded, required this.downloaded});

  final int uploaded;
  final int downloaded;
}

/// PocketBase connection. Set the address when you run the app:
/// flutter run --dart-define=PB_URL=http://192.168.1.10:8090
/// Defaults to http://127.0.0.1:8090 (works with `adb reverse tcp:8090 tcp:8090`
/// on physical devices and emulators), and can be changed in-app.
class PocketBaseService {
  PocketBaseService._();
  static final instance = PocketBaseService._();

  static const _defaultUrl =
      String.fromEnvironment('PB_URL', defaultValue: 'http://127.0.0.1:8090');
  static const _authKey = 'pb_auth';
  static const _serverUrlKey = 'pb_server_url';
  static const _cachedRateKey = 'cached_rate_24k';
  static const _cachedRateAtKey = 'cached_rate_24k_at';
  static const _cachedSilverKey = 'cached_silver_tola';
  static const _cachedXauUsdKey = 'cached_xau_usd';
  static const _cachedUsdPkrKey = 'cached_usd_pkr';
  static const _cachedSourceKey = 'cached_rate_source';

  String _currentUrl = _defaultUrl;
  AuthStore? _authStore;
  PocketBase _pb = PocketBase(_defaultUrl);
  PocketBase get pb => _pb;

  final ValueNotifier<bool> authNotifier = ValueNotifier<bool>(false);

  bool _initialized = false;

  /// Restores persisted PocketBase auth state and server URL from SharedPreferences.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();
    if (kDebugMode) {
      final savedUrl = prefs.getString(_serverUrlKey)?.trim();
      if (savedUrl != null && savedUrl.isNotEmpty) {
        _currentUrl = savedUrl;
      }
    }
    final store = AsyncAuthStore(
      save: (String data) async => prefs.setString(_authKey, data),
      initial: prefs.getString(_authKey),
      clear: () async => prefs.remove(_authKey),
    );
    _authStore = store;
    _pb = PocketBase(_currentUrl, authStore: store);
    authNotifier.value = _pb.authStore.isValid;
    _pb.authStore.onChange.listen((_) {
      authNotifier.value = _pb.authStore.isValid;
    });
  }

  String get serverUrl => _currentUrl;

  Future<void> setServerUrl(String url) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (normalized.isEmpty) return;
    _currentUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_serverUrlKey, normalized);
    _pb = PocketBase(_currentUrl, authStore: _authStore ?? _pb.authStore);
  }

  Future<bool> checkHealth() async {
    try {
      await _pb.health.check().timeout(const Duration(seconds: 4));
      return true;
    } catch (_) {
      return false;
    }
  }

  bool get signedIn => _pb.authStore.isValid;

  String? get userId {
    final model = _pb.authStore.model;
    if (model is RecordModel) return model.id;
    return null;
  }

  String? get userEmail {
    final model = _pb.authStore.model;
    if (model is RecordModel) return model.getStringValue('email');
    return null;
  }

  String? get userName {
    final model = _pb.authStore.model;
    if (model is RecordModel) return model.getStringValue('name');
    return null;
  }

  Uri? get userAvatarUrl {
    final model = _pb.authStore.model;
    if (model is! RecordModel) return null;
    final avatar = model.getStringValue('avatar');
    if (avatar.isEmpty) return null;
    return _pb.files.getUrl(model, avatar);
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required Uint8List avatarBytes,
    required String avatarFilename,
  }) async {
    await _pb.collection('users').create(
      body: {
        'name': name,
        'email': email,
        'password': password,
        'passwordConfirm': password,
      },
      files: [
        http.MultipartFile.fromBytes(
          'avatar',
          avatarBytes,
          filename: avatarFilename,
        ),
      ],
    );
    await signIn(email, password);
  }

  Future<void> signIn(String email, String password) async {
    await _pb.collection('users').authWithPassword(email, password);
    authNotifier.value = _pb.authStore.isValid;
  }

  void signOut() {
    _pb.authStore.clear();
    authNotifier.value = false;
  }

  /// Latest gold rate (per tola, 24K) published by the admin, or null.
  Future<double?> latestRate24k() async {
    final r = await _pb.collection('gold_rates').getList(
          page: 1,
          perPage: 1,
          sort: '-created',
        );
    if (r.items.isEmpty) return null;
    return (r.items.first.data['rate_24k'] as num).toDouble();
  }

  /// Fetches daily Pakistan gold (24K/22K/21K/18K) & silver rates.
  /// Priority:
  /// 1. PocketBase `/api/rates/pakistan` hook (which also syncs `gold_rates`).
  /// 2. PocketBase `gold_rates` collection (admin rate) + live market APIs.
  /// 3. Direct live international spot (`api.gold-api.com`) + USD/PKR (`open.er-api.com`).
  /// 4. Cached rates in SharedPreferences when offline.
  Future<PakistanRates?> fetchPakistanRates() async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Try PocketBase live rates hook first.
    try {
      final data = await _pb
          .send('/api/rates/pakistan', method: 'GET')
          .timeout(const Duration(seconds: 6));
      if (data is Map && data['rate_24k'] is num) {
        final rate = (data['rate_24k'] as num).toDouble();
        if (rate > 0) {
          final result = PakistanRates(
            rate24kPerTola: rate,
            silverPerTola: (data['silver_per_tola'] as num?)?.toDouble(),
            xauUsdPerOz: (data['xau_usd'] as num?)?.toDouble(),
            usdToPkr: (data['usd_pkr'] as num?)?.toDouble(),
            source: (data['source'] as String?) ?? 'live_market',
            updatedAt: data['updated_at'] is String
                ? DateTime.tryParse(data['updated_at'] as String)
                : DateTime.now(),
            nextUpdateAt: data['next_update_at'] is String
                ? DateTime.tryParse(data['next_update_at'] as String)
                : PakistanRates.nextNoonPktUtc(DateTime.now()),
            fromCache: false,
          );
          await _cacheRates(prefs, result);
          return result;
        }
      }
    } catch (_) {
      // Fall through to direct collection / live market fetch.
    }

    // 2. Check PocketBase `gold_rates` collection for a rate from the current
    // 12:00 PM PKT cycle (ignore stale rates from before the latest noon rollover).
    final lastNoon = PakistanRates.lastNoonPktUtc(DateTime.now());
    double? pbAdminRate;
    DateTime? pbUpdatedAt;
    try {
      final list = await _pb
          .collection('gold_rates')
          .getList(page: 1, perPage: 1, sort: '-created')
          .timeout(const Duration(seconds: 4));
      if (list.items.isNotEmpty) {
        final item = list.items.first;
        final createdAt = DateTime.tryParse(item.created)?.toUtc();
        if (createdAt != null && !createdAt.isBefore(lastNoon)) {
          pbAdminRate = (item.data['rate_24k'] as num).toDouble();
          pbUpdatedAt = DateTime.tryParse(item.updated) ?? createdAt;
        }
      }
    } catch (_) {
      // PocketBase unreachable or empty.
    }

    // 3. Fetch live spot gold, silver, and USD/PKR directly from public APIs.
    final live = await _fetchLiveMarketRates();
    if (pbAdminRate != null && pbAdminRate > 0) {
      final combined = PakistanRates(
        rate24kPerTola: pbAdminRate,
        silverPerTola: live?.silverPerTola,
        xauUsdPerOz: live?.xauUsdPerOz,
        usdToPkr: live?.usdToPkr,
        updatedAt: pbUpdatedAt ?? live?.updatedAt ?? DateTime.now(),
        nextUpdateAt: PakistanRates.nextNoonPktUtc(DateTime.now()),
        source: 'pocketbase',
        fromCache: false,
      );
      await _cacheRates(prefs, combined);
      return combined;
    }

    if (live != null) {
      await _cacheRates(prefs, live);
      return live;
    }

    // 4. Offline fallback from SharedPreferences.
    final cached = prefs.getDouble(_cachedRateKey);
    if (cached == null) return null;
    final cachedAtRaw = prefs.getString(_cachedRateAtKey);
    return PakistanRates(
      rate24kPerTola: cached,
      silverPerTola: prefs.getDouble(_cachedSilverKey),
      xauUsdPerOz: prefs.getDouble(_cachedXauUsdKey),
      usdToPkr: prefs.getDouble(_cachedUsdPkrKey),
      source: prefs.getString(_cachedSourceKey) ?? 'cache',
      fromCache: true,
      updatedAt: cachedAtRaw == null ? null : DateTime.tryParse(cachedAtRaw),
    );
  }

  /// Compatibility alias used by BillCheckScreen and CompareScreen.
  Future<GoldRateSnapshot?> fetchOrCachedRate24k() => fetchPakistanRates();

  Future<PakistanRates?> _fetchLiveMarketRates() async {
    try {
      final responses = await Future.wait([
        http
            .get(Uri.parse('https://api.gold-api.com/price/XAU'))
            .timeout(const Duration(seconds: 6)),
        http
            .get(Uri.parse('https://open.er-api.com/v6/latest/USD'))
            .timeout(const Duration(seconds: 6)),
      ]);
      if (responses[0].statusCode != 200 || responses[1].statusCode != 200) {
        return null;
      }

      final xauJson = jsonDecode(responses[0].body) as Map<String, dynamic>;
      final fxJson = jsonDecode(responses[1].body) as Map<String, dynamic>;
      final xauUsd = (xauJson['price'] as num?)?.toDouble();
      final ratesMap = fxJson['rates'] as Map<String, dynamic>?;
      final usdPkr = (ratesMap?['PKR'] as num?)?.toDouble();
      if (xauUsd == null || usdPkr == null || xauUsd <= 0 || usdPkr <= 0) {
        return null;
      }

      double? xagUsd;
      try {
        final xagRes = await http
            .get(Uri.parse('https://api.gold-api.com/price/XAG'))
            .timeout(const Duration(seconds: 5));
        if (xagRes.statusCode == 200) {
          final xagJson = jsonDecode(xagRes.body) as Map<String, dynamic>;
          xagUsd = (xagJson['price'] as num?)?.toDouble();
        }
      } catch (_) {}

      final updatedAt = xauJson['updatedAt'] is String
          ? DateTime.tryParse(xauJson['updatedAt'] as String)
          : DateTime.now();

      return PakistanRates.fromSpot(
        xauUsdPerOz: xauUsd,
        usdToPkr: usdPkr,
        xagUsdPerOz: xagUsd,
        updatedAt: updatedAt,
        source: 'live_market',
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _cacheRates(SharedPreferences prefs, PakistanRates r) async {
    await prefs.setDouble(_cachedRateKey, r.rate24kPerTola);
    await prefs.setString(
      _cachedRateAtKey,
      (r.updatedAt ?? DateTime.now()).toIso8601String(),
    );
    await prefs.setString(_cachedSourceKey, r.source);
    if (r.silverPerTola != null) {
      await prefs.setDouble(_cachedSilverKey, r.silverPerTola!);
    }
    if (r.xauUsdPerOz != null) {
      await prefs.setDouble(_cachedXauUsdKey, r.xauUsdPerOz!);
    }
    if (r.usdToPkr != null) {
      await prefs.setDouble(_cachedUsdPkrKey, r.usdToPkr!);
    }
  }

  /// Backs up a raw bill map. The collection rules keep it private to its owner.
  Future<RecordModel> backupBill(Map<String, dynamic> bill) => _pb
      .collection('bills')
      .create(body: {...bill, 'owner': userId});

  /// Backs up a [SavedBill] and returns its PocketBase record ID.
  Future<String> backupSavedBill(SavedBill bill) async {
    final record = await backupBill({
      'shop_name': bill.shopName,
      'weight_grams': bill.weightGrams,
      'karat': bill.karat,
      'total': bill.total,
    });
    return record.id;
  }

  /// Fetches all bills belonging to the currently signed-in user.
  Future<List<SavedBill>> fetchRemoteBills() async {
    final records = await _pb.collection('bills').getFullList(sort: '-created');
    return records
        .map((r) => SavedBill(
              id: r.id,
              remoteId: r.id,
              createdAt: DateTime.tryParse(r.created) ?? DateTime.now(),
              shopName: r.getStringValue('shop_name').isEmpty
                  ? 'Shop'
                  : r.getStringValue('shop_name'),
              weightGrams: r.getDoubleValue('weight_grams'),
              karat: r.getIntValue('karat'),
              total: r.getDoubleValue('total'),
            ))
        .toList();
  }

  Future<void> deleteRemoteBill(String remoteId) =>
      _pb.collection('bills').delete(remoteId);

  /// Two-way backup sync between local [BillRepository] and PocketBase `bills`.
  Future<SyncSummary> syncBills(BillRepository repo) async {
    if (!signedIn) {
      throw StateError('Sign in to back up and restore bills.');
    }

    var localBills = await repo.all();
    var uploaded = 0;

    final updatedLocal = <SavedBill>[];
    for (final bill in localBills) {
      if (!bill.isBackedUp) {
        final remoteId = await backupSavedBill(bill);
        updatedLocal.add(bill.copyWith(remoteId: remoteId));
        uploaded++;
      } else {
        updatedLocal.add(bill);
      }
    }

    final remoteBills = await fetchRemoteBills();
    final knownRemoteIds = updatedLocal
        .map((b) => b.remoteId)
        .whereType<String>()
        .toSet();

    var downloaded = 0;
    for (final remote in remoteBills) {
      if (!knownRemoteIds.contains(remote.remoteId)) {
        updatedLocal.add(remote);
        downloaded++;
      }
    }

    updatedLocal.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    await repo.saveAll(updatedLocal);
    return SyncSummary(uploaded: uploaded, downloaded: downloaded);
  }
}
