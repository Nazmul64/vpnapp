import 'package:flutter_test/flutter_test.dart';
import 'package:sensei_tunnel/main.dart';
import 'package:sensei_tunnel/screens/tunnel/xj_home_screen.dart';

void main() {
  testWidgets('MK Tunnel VPN app renders cleanly without launch crash', (WidgetTester tester) async {
    await tester.pumpWidget(const MkTunnelApp());
    await tester.pump();
    expect(find.byType(MkMainScreen), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Disconnected'), findsOneWidget);
  });
}
