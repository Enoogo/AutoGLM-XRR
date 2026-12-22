import 'package:flutter_test/flutter_test.dart';
import 'package:xrr/main.dart' as app;

void main() {
  testWidgets('The application mounts', (tester) async {
    app.main();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
