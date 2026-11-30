import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mysun_app/core/theme/app_theme.dart';
import 'package:mysun_app/data/mock/mock_data.dart';
import 'package:mysun_app/widgets/bus_schedule_tile.dart';
import 'package:mysun_app/widgets/category_chips.dart';
import 'package:mysun_app/widgets/state_views.dart';
import 'package:mysun_app/widgets/transport_card.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('compact layouts support enlarged text in $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final widgets = <Widget>[
        BusScheduleTile(MockData.busSchedules.first),
        TransportCard(MockData.transportProviders.first, onCall: () {}),
        CategoryChips(
            options: const ['All', 'Academic', 'Administration'],
            selected: 'All',
            onSelected: (_) {}),
        const EmptyState(
            icon: Icons.event_outlined,
            title: 'No events',
            message: 'Check back soon.'),
        ErrorView(message: 'Unable to connect', onRetry: () {}),
        const SizedBox(height: 180, child: LoadingView()),
      ];
      for (final widget in widgets) {
        await tester.pumpWidget(MaterialApp(
          theme: brightness == Brightness.light
              ? AppTheme.light()
              : AppTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(body: SingleChildScrollView(child: widget)),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull,
            reason: '${widget.runtimeType} at 360dp and 2x text');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
