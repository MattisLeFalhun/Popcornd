import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popcornd/app.dart';

void main() {
  testWidgets('App boots and shows the bottom navigation bar', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: PopcorndApp()),
    );
    await tester.pumpAndSettle();

    // Use findsWidgets (>=1) rather than findsOneWidget: whether inactive
    // branches are pre-built alongside their nav label depends on go_router's
    // internal lazy-loading behavior, which isn't part of this test's contract.
    expect(find.text('Movies'), findsWidgets);
    expect(find.text('TV Shows'), findsWidgets);
    expect(find.text('Search'), findsWidgets);
    expect(find.text('Profile'), findsWidgets);
  });
}
