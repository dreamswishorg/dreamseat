import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dreameats/core/theme.dart';
import 'package:dreameats/features/merchant/merchant_dashboard.dart';
import 'package:dreameats/providers/app_state.dart';

import 'merchant_phone_layout_test.dart' show MerchantAppStateForTest;

/// Merchant portal on a phone: every tab must clear the tap-target and label
/// guidelines, the same bar the customer app is held to.
void main() {
  const tabs = <String, IconData>{
    'Home': Icons.home_outlined,
    'Orders': Icons.receipt_long_outlined,
    'Listings': Icons.inventory_2_outlined,
    'Verify': Icons.qr_code_scanner_rounded,
    'Shop': Icons.storefront_outlined,
  };
  for (final e in tabs.entries) {
    testWidgets('merchant ${e.key}: tap targets and labels', (tester) async {
      final handle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [appStateProvider.overrideWith(() => MerchantAppStateForTest())],
        child: MaterialApp(theme: AppTheme.lightTheme, home: const MerchantDashboardScreen()),
      ));
      await tester.pump();
      if (find.byIcon(e.value).evaluate().isNotEmpty) {
        await tester.tap(find.byIcon(e.value).first, warnIfMissed: false);
      }
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }
}
