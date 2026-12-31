import 'package:flutter_test/flutter_test.dart';
import 'package:study_tracker/main.dart';

void main() {
  testWidgets('StudyTrackerApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const StudyTrackerApp(initialDarkMode: false));
    expect(find.byType(StudyTrackerApp), findsOneWidget);
  });
}
