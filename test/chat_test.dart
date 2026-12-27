import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zewar_hisaab/features/chat/chat_screen.dart';
import 'package:zewar_hisaab/main.dart';

void main() {
  testWidgets('Signed-out chat requires login before sending', (tester) async {
    await tester.pumpWidget(const ZewarApp(home: ChatScreen()));
    final input = tester.widget<TextField>(find.byType(TextField));
    expect(input.enabled, isFalse);
    expect(input.maxLength, 500);
    final send = find.widgetWithIcon(IconButton, Icons.send);
    expect(tester.widget<IconButton>(send).onPressed, isNull);
  });
}
