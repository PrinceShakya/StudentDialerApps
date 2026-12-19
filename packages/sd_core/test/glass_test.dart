import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';

void main() {
  testWidgets('glass panel renders child at >= 78% opacity', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: GlassBackdrop(child: GlassPanel(child: Text('x'))),
    ));
    expect(find.text('x'), findsOneWidget);
    final box = t.widget<DecoratedBox>(find.descendant(
        of: find.byType(GlassPanel), matching: find.byType(DecoratedBox)).first);
    final color = (box.decoration as BoxDecoration).color!;
    expect(color.a, greaterThanOrEqualTo(0.78));
  });

  testWidgets('count badge shows number', (t) async {
    await t.pumpWidget(const MaterialApp(home: CountBadge(3)));
    expect(find.text('3'), findsOneWidget);
  });
}
