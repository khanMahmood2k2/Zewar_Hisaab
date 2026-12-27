import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zewar_hisaab/core/bill_calculator.dart';
import 'package:zewar_hisaab/core/bill_numbers.dart';
import 'package:zewar_hisaab/core/units.dart';
import 'package:zewar_hisaab/data/bill_repository.dart';
import 'package:zewar_hisaab/features/account/account_backup_screen.dart';
import 'package:zewar_hisaab/features/account/edit_profile_screen.dart';
import 'package:zewar_hisaab/features/bill_check/bill_check_screen.dart';
import 'package:zewar_hisaab/features/shops/shop_preview.dart';
import 'package:zewar_hisaab/main.dart';
import 'package:zewar_hisaab/features/home/home_screen.dart';
import 'package:zewar_hisaab/services/locale_service.dart';
import 'package:zewar_hisaab/services/theme_service.dart';
import 'package:zewar_hisaab/models/bill.dart';
import 'package:zewar_hisaab/models/gold_shop.dart';
import 'package:zewar_hisaab/models/scanned_bill_data.dart';

Future<void> tapLabel(WidgetTester tester, String label) async {
  await tester.pumpAndSettle();
  if (find.text(label).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.text(label), 120,
        scrollable: find.byType(Scrollable).first);
  }
  final target = find.text(label).last;
  await Scrollable.ensureVisible(tester.element(target), alignment: .5);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Pakistani and western grouping, Urdu digits, malformed amounts', () {
    for (final value in [
      '398,500.25',
      '3,98,500.25',
      '۳۹۸٬۵۰۰٫۲۵',
      '٣٩٨٥٠٠.٢٥'
    ]) {
      expect(BillNumbers.parse(value), 398500.25);
    }
    for (final value in [
      '-1',
      '3,98',
      'NaN',
      'Infinity',
      '33..2',
      '1e5',
      '',
      ',',
      '.'
    ]) {
      expect(BillNumbers.parse(value), isNull);
    }
  });

  test(
      'manual benchmark for every karat, mixed weights, both gaps and flat fees',
      () {
    // 1 tola + 5 masha + 4 ratti = 140/96 tola.
    // At 230400/tola, each ratti is 2400 at 24K or 100 per karat.
    for (final k in Karat.values) {
      for (final fee in [null, 5200.50]) {
        final r = BillCalculator.check(BillInput(
          weightGrams: Units.toGrams(tola: 1, masha: 5, ratti: 4),
          karat: k,
          ratePerTola24k: 230400,
          makingPercent: fee == null ? 7 : 0,
          makingAmount: fee,
          wastagePercent: 2.5,
          stonesCost: 256.50,
          shopTotal: 310000,
        ));
        final gold = 14000.0 * k.value;
        final expected = gold + (fee ?? 980 * k.value) + 350 * k.value + 256.50;
        expect(r.goldValue, closeTo(gold, 1e-7));
        expect(r.total, closeTo(expected, 1e-7));
        expect(r.gapToShop, closeTo(310000 - expected, 1e-7));
      }
    }
  });

  test('zero, negative, nonfinite and overflowing inputs are rejected', () {
    for (final value in [-1.0, 0.0, double.nan, double.infinity, 1e307]) {
      expect(
          () => BillCalculator.check(BillInput(
              weightGrams: 20,
              karat: Karat.k18,
              ratePerTola24k: value,
              makingPercent: 5)),
          throwsArgumentError);
    }
    expect(
        () => BillCalculator.check(const BillInput(
            weightGrams: 20,
            karat: Karat.k18,
            ratePerTola24k: 150000,
            makingPercent: -1)),
        throwsArgumentError);
  });

  test('scanner preserves decimal grams and an explicit zero making fee', () {
    final scan = ScannedBillData.fromJson({
      'grams': 8.015,
      'karat': 22,
      'making_amount': 0,
      'rate_per_tola_24k': '3,98,500.25'
    });
    final w = scan.resolvedWeight!;
    expect(Units.toGrams(tola: w.tola, masha: w.masha, ratti: w.ratti),
        closeTo(8.015, 1e-12));
    expect(scan.resolvedMakingPercent(), 0);
    expect(scan.ratePerTola24k, 398500.25);
  });

  test('guest bills are imported explicitly and kept separate by account',
      () async {
    final guest = BillRepository();
    final user = BillRepository(owner: 'first');
    await guest.put(SavedBill(
        id: 'local',
        shopName: 'Before',
        createdAt: DateTime(2025),
        weightGrams: 4,
        karat: 18,
        total: 20000));
    expect(await user.all(), isEmpty);
    await user.importGuestBills();
    expect(await guest.all(), isEmpty);
    expect((await user.all()).single.shopName, 'Before');
    expect(await BillRepository(owner: 'second').all(), isEmpty);
  });

  testWidgets('create, review, save, reopen, edit and update one record',
      (tester) async {
    await tester.pumpWidget(const ZewarApp(
        home:
            BillCheckScreen(initialRate: 360000, initialShop: 'Sample Store')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Total on shop bill (Rs, optional)'),
        '3,64,000');
    await tapLabel(tester, 'Check bill');
    expect(find.text('Rs 363,000'), findsOneWidget);
    expect(find.text('Shop total is Rs 1,000 higher'), findsOneWidget);
    await tapLabel(tester, 'Save record');
    final repo = BillRepository();
    final original = (await repo.all()).single;
    expect(original.calculation!.shopTotal, 364000);
    await tester.pumpWidget(const ZewarApp(home: AccountBackupScreen()));
    await tester.pumpAndSettle();
    await tapLabel(tester, 'Sample Store');
    await tapLabel(tester, 'Edit bill');
    expect(find.text('360000'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextField, 'Making charges (%)'), '5');
    await tapLabel(tester, 'Check bill');
    expect(find.text('Rs 346,500'), findsOneWidget);
    await tapLabel(tester, 'Save changes');
    final update = (await repo.all()).single;
    expect(update.id, original.id);
    expect(update.createdAt, original.createdAt);
    expect(update.calculation!.makingPercent, 5);
    expect(update.total, 346500);
    await tapLabel(tester, 'Compare shops');
    expect(find.widgetWithText(TextField, 'Sample Store'), findsOneWidget);
    expect(find.widgetWithText(TextField, '5'), findsOneWidget);
    await tapLabel(tester, 'Compare quotes');
    expect(find.textContaining('Sample Store is cheaper'), findsOneWidget);
  });

  testWidgets('legacy bill edits preserve amount without inventing a rate',
      (tester) async {
    final old = SavedBill(
        id: 'old',
        createdAt: DateTime(2024),
        shopName: 'Legacy',
        weightGrams: 10,
        karat: 21,
        total: 300000);
    await BillRepository().put(old);
    await tester.pumpWidget(ZewarApp(home: BillCheckScreen(bill: old)));
    await tapLabel(tester, 'Edit bill');
    await tester.enterText(
        find.widgetWithText(TextField, 'Shop name (optional)'), 'Renamed');
    await tapLabel(tester, 'Bill breakdown');
    await tapLabel(tester, 'Save changes');
    final after = (await BillRepository().all()).single;
    expect(after.shopName, 'Renamed');
    expect(after.calculation, isNull);
    expect(after.total, 300000);
  });

  testWidgets('incomplete bill cannot reach review', (tester) async {
    await tester
        .pumpWidget(const ZewarApp(home: BillCheckScreen(initialRate: 0)));
    await tapLabel(tester, 'Check bill');
    expect(find.text('Save record'), findsNothing);
    expect(find.text('Check value'), findsWidgets);
  });

  testWidgets(
      'profile change checks the current password and confirmation locally',
      (tester) async {
    await tester.pumpWidget(const ZewarApp(home: EditProfileScreen()));
    await tester.enterText(
        find.widgetWithText(TextField, 'Full name'), 'Sample');
    await tapLabel(tester, 'Change password');
    await tapLabel(tester, 'Save changes');
    expect(find.text('Enter your current password.'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextField, 'Current password'), 'abc12345');
    await tester.enterText(
        find.widgetWithText(TextField, 'New password'), 'example123');
    await tapLabel(tester, 'Save changes');
    expect(find.text('New passwords do not match.'), findsOneWidget);
  });

  testWidgets('shop preview handles long names on a narrow screen',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 300,
                height: 166,
                child: ShopPreview(
                  shop: const GoldShop(
                      id: 'abc',
                      name: 'A very long gold jewellery shop name',
                      city: 'Rawalpindi',
                      address: 'main market',
                      latitude: 33,
                      longitude: 73,
                      phone: '12345'),
                  distance: '1260 km',
                  bookmark: IconButton(
                      onPressed: () {}, icon: const Icon(Icons.bookmark)),
                  onCollapse: () {},
                  onDetails: () {},
                  onRoute: () {},
                  onDirections: () {},
                  onCall: () {},
                )))));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'narrow Urdu dark dashboard and bill entry render without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(340, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await LocaleService.instance.setLocale(const Locale('ur'));
    await ThemeService.instance.setMode(ThemeMode.dark);
    await tester.pumpWidget(const ZewarApp(home: HomeScreen()));
    await tester.pumpAndSettle();
    await tapLabel(tester, '18K');
    expect(tester.takeException(), isNull);
    await tester
        .pumpWidget(const ZewarApp(home: BillCheckScreen(initialRate: 380000)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await LocaleService.instance.setLocale(const Locale('en'));
    await ThemeService.instance.setMode(ThemeMode.light);
    await tester.pumpAndSettle();
  });
}
