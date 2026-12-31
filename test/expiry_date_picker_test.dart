import 'package:family_doc/features/documents/presentation/widgets/expiry_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only a day after today is a future date', () {
    final now = DateTime(2026, 12, 31, 15);
    expect(isFutureDate(DateTime(2027, 1, 1), now: now), isTrue);
    expect(isFutureDate(DateTime(2026, 12, 31, 23), now: now), isFalse);
    expect(isFutureDate(DateTime(2026, 12, 30), now: now), isFalse);
  });

  testWidgets('picker starts tomorrow, even for a passed date', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                pickExpiryDate(context, initial: DateTime(2020, 1, 1)),
            child: const Text('pick'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('pick'));
    await tester.pumpAndSettle();

    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(isFutureDate(picker.firstDate), isTrue);
    expect(picker.initialDate, picker.firstDate);
  });
}
