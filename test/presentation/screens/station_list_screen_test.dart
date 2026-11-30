// ABOUTME: Tests station search, selection, and accessible controls.
// ABOUTME: Covers Serbian names and station navigation without a map.

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:udahni/core/theme/app_theme.dart';
import 'package:udahni/data/models/locations.dart';
import 'package:udahni/presentation/screens/station_list_screen.dart';

final _locations = [
  Locations(
    id: 1,
    name: 'Beograd',
    latitude: 44,
    longitude: 20,
    description: '',
  ),
  Locations(id: 2, name: 'Čačak', latitude: 43, longitude: 20, description: ''),
  Locations(id: 3, name: 'Niš', latitude: 43, longitude: 21, description: ''),
  Locations(
    id: 4,
    name: 'Đuprija',
    latitude: 43,
    longitude: 21,
    description: '',
  ),
];

Future<void> _showList(
  WidgetTester tester, {
  List<Locations>? locations,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: StationListScreen(locations: locations ?? _locations),
    ),
  );
}

void main() {
  testWidgets('shows every station and filters forgiving Serbian names', (
    tester,
  ) async {
    await _showList(tester);
    for (final location in _locations) {
      expect(find.text(location.name), findsOneWidget);
    }

    for (final query in ['  CACAK  ', 'čač', 'ЧАЧАК']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump();
      expect(find.text('Čačak'), findsOneWidget);
      expect(find.text('Beograd'), findsNothing);
      expect(find.text('Niš'), findsNothing);
    }

    await tester.enterText(find.byType(TextField), 'djup');
    await tester.pump();
    expect(find.text('Đuprija'), findsOneWidget);
  });

  testWidgets('clear search restores stations and retains editing focus', (
    tester,
  ) async {
    await _showList(tester);
    await tester.enterText(find.byType(TextField), 'nepoznato');
    await tester.pump();
    expect(find.text('Nema pronađenih stanica.'), findsOneWidget);

    await tester.tap(find.byTooltip('Obriši pretragu'));
    await tester.pump();

    expect(find.text('Beograd'), findsOneWidget);
    expect(find.text('Čačak'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('provides native accessible search, station, and clear actions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await _showList(tester);

      final search = tester
          .getSemantics(find.byType(EditableText))
          .getSemanticsData();
      expect(search.flagsCollection.isTextField, isTrue);
      expect(search.label, contains('Pretraži stanice'));
      final station = tester.getSemantics(find.text('Beograd'));
      expect(station.getSemanticsData().flagsCollection.isButton, isTrue);
      expect(station.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(
        tester.getSize(find.widgetWithText(ListTile, 'Beograd')).height,
        greaterThanOrEqualTo(48),
      );

      await tester.enterText(find.byType(TextField), 'ni');
      await tester.pump();
      final clear = tester.getSemantics(find.byTooltip('Obriši pretragu'));
      expect(clear.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(clear.getSemanticsData().tooltip, 'Obriši pretragu');
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('returns the selected station through Navigator', (tester) async {
    Locations? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selected = await Navigator.of(context).push<Locations>(
                  MaterialPageRoute(
                    builder: (_) => StationListScreen(locations: _locations),
                  ),
                );
              },
              child: const Text('Otvori stanice'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Otvori stanice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Niš'));
    await tester.pumpAndSettle();
    expect(selected, same(_locations[2]));
    expect(find.text('Otvori stanice'), findsOneWidget);
  });

  testWidgets('supports empty locations and large text without overflow', (
    tester,
  ) async {
    await _showList(tester, locations: [], textScale: 2);
    expect(find.text('Nema dostupnih stanica.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _showList(tester, textScale: 2);
    expect(find.text('Beograd'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
