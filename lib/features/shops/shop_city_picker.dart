import 'package:material_ui/material_ui.dart';

import '../../l10n/app_strings.dart';
import '../../models/gold_shop.dart';

/// The picker includes towns that have no hard-coded map center.
Future<String?> pickShopCity(
  BuildContext context,
  List<GoldShop> shops,
  String selected,
) {
  final s = AppStrings.of(context);
  final counts = <String, int>{};
  for (final shop in shops) {
    counts.update(shop.city, (value) => value + 1, ifAbsent: () => 1);
  }
  final cities = counts.keys.toList()..sort();
  var query = '';
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final matches =
            cities.where((city) => city.toLowerCase().contains(query)).toList();
        return AlertDialog(
          title: Text(s.cityLabel),
          content: SizedBox(
            width: 400,
            height: 440,
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: s.cityLabel,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      update(() => query = value.trim().toLowerCase()),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: matches.length + 1,
                    itemBuilder: (context, i) {
                      final city = i == 0 ? 'All' : matches[i - 1];
                      return ListTile(
                        title: Text(i == 0 ? s.allCitiesLabel : city),
                        trailing: Text(
                            (i == 0 ? shops.length : counts[city]).toString()),
                        selected: city == selected,
                        onTap: () => Navigator.pop(context, city),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
