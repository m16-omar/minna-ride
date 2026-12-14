import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minna_ride/config/theme.dart';
import 'package:minna_ride/models/support.dart';
import 'package:minna_ride/screens/safety/safety_screen.dart';
import 'package:minna_ride/screens/support/help_screen.dart';
import 'package:minna_ride/screens/support/report_problem_screen.dart';
import 'package:minna_ride/state/app_state.dart';
import 'package:minna_ride/widgets/common.dart';
import 'package:minna_ride/data/dummy_data.dart';
import 'package:provider/provider.dart';

Widget _wrap(AppState app, Widget child) => ChangeNotifierProvider.value(
      value: app,
      child: MaterialApp(theme: AppTheme.light, home: child),
    );

void main() {
  testWidgets('Safety screen shows 112, contacts and tips', (tester) async {
    final app = AppState()..contacts = [const EmergencyContact(name: 'Mum', phone: '+2348032223333')];
    await tester.pumpWidget(_wrap(app, const SafetyScreen()));
    expect(find.text('Call 112'), findsOneWidget);
    expect(find.text('Mum'), findsOneWidget);
    expect(find.text('1/5'), findsOneWidget);
    expect(find.text('Add another contact'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Report a safety concern'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Trust your instincts'), findsOneWidget);
  });

  testWidgets('Help screen lists reports with replies and FAQs', (tester) async {
    final app = AppState()
      ..tickets = [
        SupportTicket(category: 'lost_item', message: 'Left my umbrella', status: 'resolved',
            reply: 'Your driver has it.', createdAt: DateTime(2026, 12, 8)),
        SupportTicket(category: 'payment', message: 'Charged twice', createdAt: DateTime(2026, 12, 9)),
      ];
    await tester.pumpWidget(_wrap(app, const HelpScreen()));
    expect(find.text('How can we help?'), findsOneWidget);
    expect(find.text('Report a problem'), findsOneWidget);
    expect(find.text('Your driver has it.'), findsOneWidget);
    expect(find.text('Replied'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('How does SOS work?'), 300, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('How does SOS work?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How does SOS work?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('tap the red SOS button'), findsOneWidget);
  });

  testWidgets('Report screen asks for detail before sending', (tester) async {
    final app = AppState();
    await tester.pumpWidget(_wrap(app, const ReportProblemScreen(args: ReportArgs(category: 'safety'))));
    expect(find.textContaining('call 112 first'), findsOneWidget); // safety warning shown
    await tester.tap(find.text('Lost item'));
    await tester.pump();
    expect(find.textContaining('call 112 first'), findsNothing);
    await tester.scrollUntilVisible(find.text('Send report'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send report'));
    await tester.pump();
    expect(find.text('Please describe the problem in a sentence or two.'), findsOneWidget);
  });

  testWidgets('Demo driver avatars come from the bundled pictures', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Avatar(name: 'Usman Garba', url: '/static/avatars/m5.png')));
    final a = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect((a.foregroundImage as AssetImage).assetName, 'assets/avatars/m5.png');
    final usman = DummyData.driversAround(9.6, 6.5).firstWhere((d) => d.name == 'Usman Garba');
    expect(usman.photoUrl, '/static/avatars/m5.png');
  });
}
