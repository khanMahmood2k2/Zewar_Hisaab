// Run against a disposable local PocketBase with project migrations applied.
// flutter test tool/tests/account_flow_test.dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zewar_hisaab/core/bill_calculator.dart';
import 'package:zewar_hisaab/core/units.dart';
import 'package:zewar_hisaab/models/bill.dart';
import 'package:zewar_hisaab/services/pocketbase_service.dart';

void main() {
  test(
      'local account, profile edits, cloud bill lifecycle and account isolation',
      () async {
    // This integration test lives outside test/ to avoid requiring a running server in unit tests.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final service = PocketBaseService.instance;
    await service.init();
    await service.setServerUrl('http://127.0.0.1:18096');
    final email = '${SavedBill.newId()}@example.com';
    final oldPassword = SavedBill.newId();
    final newPassword = SavedBill.newId();
    final photo = await File('assets/branding/logo_mark.png').readAsBytes();
    await service.signUp(
        name: 'Test customer',
        email: email,
        password: oldPassword,
        avatarBytes: photo,
        avatarFilename: 'first.png');
    final firstAvatar = service.userAvatarUrl;
    await service.updateProfile(
        name: 'Edited customer', avatar: photo, filename: 'second.png');
    expect(service.userName, 'Edited customer');
    expect(service.userAvatarUrl, isNot(firstAvatar));
    await service.updateProfile(
        name: 'Edited customer',
        oldPassword: oldPassword,
        password: newPassword);
    expect(service.signedIn, isTrue);
    final repo = service.billRepository;
    const input = BillInput(
        weightGrams: Units.tolaInGrams,
        karat: Karat.k22,
        ratePerTola24k: 360000,
        makingPercent: 10,
        wastagePercent: 1,
        stonesCost: 300,
        shopTotal: 370000);
    final saved = await service.saveBill(SavedBill(
        id: SavedBill.newId(),
        createdAt: DateTime.now(),
        shopName: 'Initial shop',
        weightGrams: input.weightGrams,
        karat: 22,
        total: BillCalculator.check(input).total,
        calculation: input));
    expect(saved.isBackedUp, isTrue);
    final changed =
        SavedBill.fromJson({...saved.toJson(), 'shopName': 'Edited shop'});
    final edited = await service.saveBill(changed);
    expect(edited.remoteId, saved.remoteId);
    await repo.saveAll([]);
    await service.syncBills();
    final restored = (await repo.all()).single;
    expect(restored.shopName, 'Edited shop');
    expect(restored.calculation!.shopTotal, 370000);
    expect(restored.calculation!.ratePerTola24k, 360000);
    // Model a local edit saved while disconnected, retaining the remote ID.
    final deferred = SavedBill.fromJson({
      ...restored.toJson(),
      'shopName': 'Pending update',
      'pending': true,
    });
    await repo.put(deferred);
    expect((await service.syncBills()).uploaded, 1);
    final retried = (await service.fetchRemoteBills()).single;
    expect(retried.id, restored.remoteId);
    expect(retried.shopName, 'Pending update');
    expect((await service.syncBills()).uploaded, 0);
    service.signOut();
    expect(await service.billRepository.all(), isEmpty);
    await service.signIn(email, newPassword);
    await service.deleteRemoteBill(edited.remoteId!);
    await service.syncBills();
    expect(await repo.all(), isEmpty);
  });
}
