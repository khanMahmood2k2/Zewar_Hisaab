import 'package:shared_preferences/shared_preferences.dart';
import '../models/bill.dart';

/// Each signed-in account gets its own cache. The original device key holds
/// guest bills and pre-upgrade rows whose owner is not known locally.
class BillRepository {
  BillRepository({this.owner});
  final String? owner;
  String get _key => owner == null ? 'saved_bills' : 'saved_bills:$owner';

  Future<List<SavedBill>> _read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    return raw == null ? [] : SavedBill.decodeList(raw);
  }

  Future<List<SavedBill>> all() async {
    final list = await _read();
    if (owner == null) list.removeWhere((bill) => bill.remoteId != null);
    return list;
  }

  Future<void> saveAll(List<SavedBill> bills) async {
    final hidden = owner == null
        ? (await _read()).where((b) => b.remoteId != null)
        : const <SavedBill>[];
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
        _key, SavedBill.encodeList([...bills, ...hidden]))) {
      throw StateError('Unable to save bills on this device');
    }
  }

  Future<void> put(SavedBill bill) async {
    final list = await all();
    final index = list.indexWhere((b) => b.id == bill.id);
    if (index == -1) {
      list.insert(0, bill);
    } else {
      list[index] = bill;
    }
    await saveAll(list);
  }

  Future<void> remove(String id) async {
    final list = (await all())..removeWhere((b) => b.id == id);
    await saveAll(list);
  }

  /// Explicitly move guest records only when the account holder chooses to.
  Future<void> importGuestBills() async {
    if (owner == null) throw StateError('Missing account');
    final guest = BillRepository();
    for (final bill in await guest.all()) {
      await put(bill);
      await guest.remove(bill.id);
    }
  }
}
