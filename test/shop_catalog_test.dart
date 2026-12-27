import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zewar_hisaab/features/shops/shop_city_picker.dart';
import 'package:zewar_hisaab/main.dart';
import 'package:zewar_hisaab/services/shop_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('December shop snapshot has stable PocketBase IDs and valid coordinates',
      () async {
    final catalog = await ShopCatalog.load();
    expect(catalog.credits, contains('Community Data License Agreement'));
    expect(catalog.shops.length, 788);
    expect(catalog.shops.map((s) => s.id).toSet().length, catalog.shops.length);
    for (final shop in catalog.shops) {
      expect(shop.id, matches(RegExp(r'^[a-z0-9]{15}$')));
      expect(shop.name.trim().length, greaterThanOrEqualTo(2));
      expect(shop.city, isNotEmpty);
      expect(shop.latitude, inInclusiveRange(23.5, 37.2));
      expect(shop.longitude, inInclusiveRange(60.8, 77.9));
    }
  });

  testWidgets('picker finds a town outside the original shortcuts',
      (tester) async {
    final catalog = await tester.runAsync(ShopCatalog.load);
    String? chosen;
    await tester.pumpWidget(ZewarApp(
        home: Scaffold(
            body: Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          chosen = await pickShopCity(context, catalog!.shops, 'All');
        },
        child: const Text('Open cities'),
      ),
    ))));
    await tester.tap(find.text('Open cities'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sargod');
    await tester.pumpAndSettle();
    expect(find.text('13'), findsOneWidget);
    await tester.tap(find.text('Sargodha'));
    await tester.pumpAndSettle();
    expect(chosen, 'Sargodha');
  });
}
