import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dreameats/core/theme.dart';
import 'package:dreameats/features/admin/admin_dashboard.dart';
import 'package:dreameats/providers/app_state.dart';

import 'support/customer_fixture.dart';

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [appStateProvider.overrideWith(() => AdminStateForTest())],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const AdminDashboardScreen()),
  ));
  await tester.pump(const Duration(milliseconds: 900));
}

void main() {
  for (final size in const [Size(390, 844), Size(1280, 800), Size(1920, 1080)]) {
    testWidgets('admin console renders at ${size.width.toInt()}px', (tester) async {
      await _pump(tester, size);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('admin console: tap targets and labels (phone)', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const Size(390, 844));
    tester.takeException();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
