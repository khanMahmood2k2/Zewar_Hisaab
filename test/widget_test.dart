import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zewar_hisaab/features/auth/auth_screen.dart';
import 'package:zewar_hisaab/features/bill_check/bill_check_screen.dart';
import 'package:zewar_hisaab/features/compare/compare_screen.dart';
import 'package:zewar_hisaab/features/home/home_screen.dart';
import 'package:zewar_hisaab/features/shops/map_clustering.dart';
import 'package:zewar_hisaab/features/shops/shops_map_screen.dart';
import 'package:zewar_hisaab/features/splash/splash_screen.dart';
import 'package:zewar_hisaab/main.dart';
import 'package:zewar_hisaab/models/gold_shop.dart';
import 'package:zewar_hisaab/models/scanned_bill_data.dart';
import 'package:zewar_hisaab/services/locale_service.dart';
import 'package:zewar_hisaab/services/shop_service.dart';
import 'package:zewar_hisaab/services/shop_catalog.dart';
import 'package:zewar_hisaab/services/theme_service.dart';
import 'package:latlong2/latlong.dart';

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

  test('GoldShop geodesic distance, formatting, phone parsing, and city detection',
      () {
    // Rang Mahal (31.5761, 74.3168) to Liberty Market (31.5112, 74.3414) ~ 7.58 km
    final distM = GoldShop.haversineMeters(31.5761, 74.3168, 31.5112, 74.3414);
    expect(distM, inInclusiveRange(7400, 7800));
    expect(GoldShop.formatDistance(420), '420 m');
    expect(GoldShop.formatDistance(distM), '7.6 km');
    expect(GoldShop.formatDistance(24800), '25 km');

    const shop = GoldShop(
      id: 's1',
      name: 'Al-Haram Jewellers',
      city: 'Lahore',
      address: 'Liberty Market, Lahore',
      latitude: 31.5112,
      longitude: 74.3414,
      phone: '+92 42 3575-1234 / 0300-1112233',
    );
    expect(shop.hasPhone, isTrue);
    expect(shop.primaryPhone, '+924235751234');
    expect(ShopService.nearestCityName(31.52, 74.34), 'Lahore');
    expect(ShopService.nearestCityName(24.86, 67.01), 'Karachi');
    expect(ShopService.nearestCityName(33.71, 73.05), 'Islamabad');

    const route = ShopRouteResult(
      points: [LatLng(31.5761, 74.3168), LatLng(31.5112, 74.3414)],
      distanceMeters: 9400,
      durationSeconds: 1140,
    );
    expect(route.formattedDistance, '9.4 km');
    expect(route.formattedDuration, '19 min');
  });

  test('MapClusterer groups nearby shops at low zoom and unclusters at street zoom',
      () {
    const shops = [
      GoldShop(
        id: 'lhr_1',
        name: 'Shop 1',
        city: 'Lahore',
        address: 'Shah Alam',
        latitude: 31.5761,
        longitude: 74.3168,
        averageRating: 4.8,
        reviewCount: 4,
      ),
      GoldShop(
        id: 'lhr_2',
        name: 'Shop 2',
        city: 'Lahore',
        address: 'Rang Mahal',
        latitude: 31.5768,
        longitude: 74.3175,
        averageRating: 4.2,
        reviewCount: 2,
      ),
      GoldShop(
        id: 'khi_1',
        name: 'Karachi Saddar',
        city: 'Karachi',
        address: 'Saddar',
        latitude: 24.8532,
        longitude: 67.0011,
      ),
    ];

    // At zoom 10, the two adjacent Lahore shops cluster into 1 node + 1 Karachi node.
    final zoomedOut = MapClusterer.cluster(shops, 10.0);
    expect(zoomedOut.length, 2);
    final clusterNode = zoomedOut.firstWhere((n) => n.isCluster);
    expect(clusterNode.count, 2);
    expect(clusterNode.bestRating, 4.8);

    // Keeping lhr_1 selected keeps it unclustered even at zoom 10.
    final withSelected =
        MapClusterer.cluster(shops, 10.0, selectedShopId: 'lhr_1');
    expect(withSelected.length, 3);
    expect(withSelected.every((n) => !n.isCluster), isTrue);

    // At street zoom (>= 15), every shop renders individually.
    final streetZoom = MapClusterer.cluster(shops, 16.0);
    expect(streetZoom.length, 3);
    expect(streetZoom.every((n) => !n.isCluster), isTrue);
  });

  testWidgets('ShopsMapScreen renders Google-Maps-style controls, filters, and carousel',
      (WidgetTester tester) async {
    // The large offline asset decodes on an isolate, outside the test clock.
    await tester.runAsync(ShopCatalog.load);
    await tester.pumpWidget(const ZewarApp(home: ShopsMapScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Floating search pill & filter chips
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Nearest'), findsOneWidget);
    expect(find.text('4.0★+'), findsOneWidget);
    expect(find.text('Has phone'), findsOneWidget);

    // Tapping the sort chip toggles from Nearest -> Top rated
    await tester.tap(find.text('Nearest'));
    await tester.pump();
    expect(find.text('Top rated'), findsOneWidget);

    // Floating map action buttons (Layers, GPS My Location, Add shop)
    expect(find.byIcon(Icons.layers_outlined), findsOneWidget);
    expect(find.byIcon(Icons.location_searching_rounded), findsOneWidget);
    expect(find.byIcon(Icons.add_business_outlined), findsOneWidget);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(Icons.location_city), findsOneWidget);
    // Opening the Map Layers picker displays the available map styles
    await tester.tap(find.byIcon(Icons.layers_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Satellite'), findsOneWidget);
    expect(find.text('Modern'), findsOneWidget);
  });
}
