import 'package:shared_preferences/shared_preferences.dart';
import '../models/bill.dart';

/// Local storage for saved bills. This skeleton uses shared_preferences.
/// Replace the body with Drift (SQLite) later; keep these methods.
class BillRepository {
  static const _key = 'saved_bills';

  Future<List<SavedBill>> all() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    return raw == null ? [] : SavedBill.decodeList(raw);
  }

  Future<void> add(SavedBill bill) async {
    final p = await SharedPreferences.getInstance();
    final list = await all()..insert(0, bill);
    await p.setString(_key, SavedBill.encodeList(list));
  }

  Future<void> saveAll(List<SavedBill> bills) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, SavedBill.encodeList(bills));
  }

  Future<void> remove(String id) async {
    final list = (await all())..removeWhere((b) => b.id == id);
    await saveAll(list);
  }

  Future<void> markBackedUp(String localId, String remoteId) async {
    final list = await all();
    final updated = [
      for (final b in list)
        if (b.id == localId) b.copyWith(remoteId: remoteId) else b,
    ];
    await saveAll(updated);
  }
}
