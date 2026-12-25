import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zewar_hisaab/features/auth/auth_screen.dart';
import 'package:zewar_hisaab/features/bill_check/bill_check_screen.dart';
import 'package:zewar_hisaab/features/compare/compare_screen.dart';
import 'package:zewar_hisaab/features/home/home_screen.dart';
import 'package:zewar_hisaab/features/splash/splash_screen.dart';
import 'package:zewar_hisaab/main.dart';
import 'package:zewar_hisaab/models/gold_shop.dart';
import 'package:zewar_hisaab/models/scanned_bill_data.dart';
import 'package:zewar_hisaab/services/locale_service.dart';
import 'package:zewar_hisaab/services/theme_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocaleService.instance.setLocale(const Locale('en'));
    await ThemeService.instance.setMode(ThemeMode.light);
  });

  testWidgets('SplashScreen routes signed-out users to AuthScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ZewarApp(
        home: SplashScreen(
          minDisplayDuration: Duration(milliseconds: 50),
          initializeServices: false,
        ),
      ),
    );

    expect(find.text('Zewar Hisaab'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Continue offline without account'), findsOneWidget);
  });

  testWidgets('ZewarApp home screen renders all modules',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ZewarApp(home: HomeScreen()));
    await tester.pump();

    expect(find.text('Zewar Hisaab'), findsWidgets);
    expect(find.text('Check a bill'), findsOneWidget);
    expect(find.text('Compare shops'), findsOneWidget);
    expect(find.text('Gold Shops Map'), findsOneWidget);
    expect(find.text('Ask Zewar assistant'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Remove Ads (Pro)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Account & Backup'), findsOneWidget);
    expect(find.text('Remove Ads (Pro)'), findsOneWidget);
  });

  testWidgets('Language toggle switches to Urdu with RTL direction',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ZewarApp(home: HomeScreen()));
    await tester.pump();

    await tester.tap(find.text('اردو'));
    await tester.pumpAndSettle();

    expect(find.text('زیور حساب'), findsWidgets);
    expect(find.text('دکانوں کا موازنہ'), findsOneWidget);
    final dir = Directionality.of(tester.element(find.text('زیور حساب').first));
    expect(dir, TextDirection.rtl);
  });

  testWidgets('Theme toggle switches between light and dark mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ZewarApp(home: HomeScreen()));
    await tester.pump();

    expect(ThemeService.instance.mode, ThemeMode.light);
    await tester.tap(find.byIcon(Icons.dark_mode_outlined));
    await tester.pumpAndSettle();
    expect(ThemeService.instance.mode, ThemeMode.dark);
    expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
  });

  testWidgets('CompareScreen compares two shop quotes',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: CompareScreen()));
    await tester.pump();

    expect(find.text('Scan quote (Photo / PDF)'), findsNWidgets(2));

    final rateFields = find.widgetWithText(TextField, '24K rate per tola (Rs)');
    expect(rateFields, findsNWidgets(2));
    await tester.enterText(rateFields.at(0), '398500');
    await tester.enterText(rateFields.at(1), '398500');

    final compareBtn = find.text('Compare quotes');
    await tester.scrollUntilVisible(
      compareBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(compareBtn);
    await tester.pumpAndSettle();

    final winnerFinder = find.textContaining('Shop A is cheaper by Rs 14612');
    await tester.scrollUntilVisible(
      winnerFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(winnerFinder, findsOneWidget);
  });

  testWidgets('AuthScreen create account requires full name and avatar photo',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ZewarApp(home: AuthScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Full name'), findsOneWidget);
    expect(find.text('Choose avatar photo'), findsOneWidget);

    final createBtn = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(createBtn);
    await tester.pumpAndSettle();
    await tester.tap(createBtn);
    await tester.pumpAndSettle();
    expect(find.text('Please enter your name.'), findsOneWidget);

    final nameField = find.widgetWithText(TextField, 'Full name');
    await tester.ensureVisible(nameField);
    await tester.enterText(nameField, 'Ayesha Khan');
    await tester.ensureVisible(createBtn);
    await tester.pumpAndSettle();
    await tester.tap(createBtn);
    await tester.pumpAndSettle();
    expect(find.text('Please choose an avatar photo.'), findsOneWidget);
  });

  test('GoldShop and ShopReview JSON round-trip', () {
    const shop = GoldShop(
      id: 'shop_1',
      name: 'Rang Mahal Sarafa Bazaar',
      city: 'Lahore',
      address: 'Shah Alam, Lahore',
      latitude: 31.5761,
      longitude: 74.3168,
      averageRating: 4.5,
      reviewCount: 2,
    );
    final decodedShop = GoldShop.fromJson(shop.toJson());
    expect(decodedShop.id, 'shop_1');
    expect(decodedShop.hasRatings, isTrue);
    expect(decodedShop.averageRating, 4.5);

    final review = ShopReview(
      id: 'rev_1',
      shopId: 'shop_1',
      reviewerId: 'u_1',
      reviewerName: 'Ayesha',
      rating: 5,
      comment: 'Transparent making charges.',
      createdAt: DateTime(2026, 12, 23),
    );
    final decodedReview = ShopReview.fromJson(review.toJson());
    expect(decodedReview.rating, 5);
    expect(decodedReview.reviewerName, 'Ayesha');
    expect(decodedReview.comment, 'Transparent making charges.');
  });

  test('ScannedBillData parses JSON, converts grams, and derives making %', () {
    final data = ScannedBillData.fromJson({
      'shop_name': 'Al-Madina Jewellers',
      'grams': 11.6638,
      'karat': 22,
      'rate_per_tola_24k': '398,500',
      'making_amount': 36529.2,
      'wastage_percent': 1.5,
      'stones_cost': 2000,
      'shop_total': 410000,
    });
    expect(data.hasAnyField, isTrue);
    expect(data.shopName, 'Al-Madina Jewellers');
    expect(data.resolvedWeight!.tola, 1);
    expect(data.ratePerTola24k, 398500);
    expect(data.resolvedMakingPercent(), closeTo(10.0, 0.05));
  });

  testWidgets('BillCheckScreen shows Photo/PDF scanner card',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: BillCheckScreen()));
    await tester.pump();
    expect(find.text('Scan bill (Photo / PDF)'), findsOneWidget);
  });
}
