import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripepod_client/stripepod_client.dart';
import 'package:stripepod_flutter/src/pages/pay_page.dart';

void main() {
  testWidgets('shows the demo product in the order summary', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: PayPage(client: Client('http://localhost:8080/'))),
    );

    expect(find.text('StripePod demo'), findsOneWidget);
    expect(find.textContaining('Arkbridge'), findsNothing);
  });

  testWidgets('mobile keeps one column on a wide screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: PayPage(client: Client('http://localhost:8080/'))),
    );

    expect(find.text('Pay \$100.00'), findsOneWidget);
    expect(find.text('Payment details'), findsNothing);
  });
}
