import 'package:flutter_test/flutter_test.dart';

import 'package:config_forwarder_app/main.dart';
import 'package:config_forwarder_app/models/forwarder_models.dart';

void main() {
  test('Models serialize and deserialize cleanly', () {
    final src = SourceChannel.fromJson({
      'id': 'src1',
      'username': '@src1',
      'title': 'Source 1',
      'enabled': true,
      'notes': 'Permission granted',
    });
    expect(src.toJson()['username'], '@src1');

    final dest = DestinationChannel.fromJson({
      'id': 'dest1',
      'username': '@dest1',
      'title': 'Dest 1',
      'enabled': true,
      'footer_text': 'Fast\n@dest1',
      'allowed_protocols': ['vless', 'singbox'],
      'source_ids': ['src1'],
      'configs_per_message': 5,
      'wrap_in_code_block': true,
      'remark_suffix': '@dest1',
    });
    expect(dest.toJson()['footer_text'], 'Fast\n@dest1');
    expect(dest.allowedProtocols, ['vless', 'singbox']);

    final settings = ForwarderSettings.fromJson({'interval_hours': 3});
    expect(settings.intervalHours, 3);
    expect(settings.enabled, true);
  });

  testWidgets('ConfigForwarderApp renders setup prompt when unconfigured', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ConfigForwarderApp());
    await tester.pumpAndSettle();

    expect(find.text('داشبورد وضعیت'), findsOneWidget);
    expect(find.text('تنظیم اتصال گیت‌هاب'), findsOneWidget);
  });
}
