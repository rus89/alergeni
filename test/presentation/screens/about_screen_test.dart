// ABOUTME: Verifies About identity, metadata, links and feedback during loading and outages.
// ABOUTME: Exercises selectable and copyable destinations when platform actions fail.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:udahni/core/errors/app_error.dart';
import 'package:udahni/core/constants/links.dart';
import 'package:udahni/core/services/external_actions.dart';
import 'package:udahni/presentation/screens/about_screen.dart';
import 'package:udahni/presentation/viewmodels/home_view_model.dart';

import '../../helpers/fake_pollen_repository.dart';
import '../../helpers/fake_external_actions.dart';
import '../../helpers/test_data.dart';

Widget _buildTestApp(FakePollenRepository repo, {ExternalActions? actions}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => HomeViewModel(pollenRepository: repo)..fetchAllergens(),
      ),
      Provider<ExternalActions>.value(value: actions ?? FakeExternalActions()),
    ],
    child: const MaterialApp(home: Scaffold(body: AboutScreen())),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  group('AboutScreen', () {
    testWidgets(
      'keeps feedback available when package metadata is unavailable',
      (tester) async {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/package_info'),
          (_) async => throw PlatformException(code: 'unavailable'),
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('dev.fluttercommunity.plus/package_info'),
            null,
          ),
        );
        final actions = FakeExternalActions();
        await tester.pumpWidget(
          _buildTestApp(
            FakePollenRepository()..allergensResult = [makeAllergen()],
            actions: actions,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pošalji povratnu informaciju'));
        await tester.pumpAndSettle();
        expect(
          actions.openedLinks.single.queryParameters['body'],
          'Aplikacija: Udahni\n\n',
        );
        expect(find.text('Serbia Open Data'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('renders version from PackageInfo', (tester) async {
      PackageInfo.setMockInitialValues(
        appName: 'Udahni',
        packageName: 'com.serbiaOpenData.udahni',
        version: '1.1.0',
        buildNumber: '3',
        buildSignature: '',
      );

      final repo = FakePollenRepository()..allergensResult = [makeAllergen()];

      await tester.pumpWidget(_buildTestApp(repo));
      await tester.pumpAndSettle();

      expect(find.text('Verzija 1.1.0'), findsOneWidget);
    });
    testWidgets('keeps identity and links available when allergens fail', (
      tester,
    ) async {
      final repo = FakePollenRepository()
        ..allergensError = const NoInternetError();
      await tester.pumpWidget(_buildTestApp(repo));
      await tester.pumpAndSettle();

      expect(find.text('Udahni'), findsOneWidget);
      expect(find.text('Serbia Open Data'), findsOneWidget);
      expect(find.text('Pošalji povratnu informaciju'), findsOneWidget);
      expect(find.text('Sve aplikacije'), findsOneWidget);
      expect(find.text('Politika privatnosti'), findsOneWidget);
      final retry = find.text('Pokušaj ponovo');
      await tester.ensureVisible(retry);
      expect(retry, findsOneWidget);

      repo.allergensError = null;
      repo.allergensResult = [makeAllergen()];
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(find.text('Breza'), findsOneWidget);
      expect(find.text('Serbia Open Data'), findsOneWidget);
    });

    testWidgets('keeps static content visible while allergens load', (
      tester,
    ) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) =>
              HomeViewModel(pollenRepository: FakePollenRepository()),
          child: const MaterialApp(home: Scaffold(body: AboutScreen())),
        ),
      );
      await tester.pump();
      expect(find.text('Serbia Open Data'), findsOneWidget);
      expect(find.text('Sve aplikacije'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
    testWidgets('opens portfolio, privacy and feedback with app version', (
      tester,
    ) async {
      PackageInfo.setMockInitialValues(
        appName: 'Udahni',
        packageName: 'com.serbiaOpenData.udahni',
        version: '1.2.3',
        buildNumber: '9',
        buildSignature: '',
      );
      final actions = FakeExternalActions();
      await tester.pumpWidget(
        _buildTestApp(
          FakePollenRepository()..allergensError = const NoInternetError(),
          actions: actions,
        ),
      );
      await tester.pumpAndSettle();
      for (final title in [
        'Sve aplikacije',
        'Politika privatnosti',
        'SEPA podaci o polenu',
        'Pošalji povratnu informaciju',
      ]) {
        final link = find.text(title);
        await tester.ensureVisible(link);
        await tester.tap(link);
        await tester.pumpAndSettle();
      }
      expect(actions.openedLinks.take(3), [
        Uri.parse('https://rus89.github.io/serbia-open-data-website/'),
        Uri.parse(
          'https://rus89.github.io/serbia-open-data-website/privacy.html',
        ),
        Uri.parse('https://data.gov.rs/sr/datasets/polen-api/'),
      ]);
      final feedback = actions.openedLinks.last;
      expect(feedback.scheme, 'mailto');
      expect(feedback.path, 'serbiaopendataapps@gmail.com');
      expect(
        feedback.queryParameters['subject'],
        'Udahni — povratne informacije',
      );
      expect(feedback.queryParameters['body'], contains('Verzija: 1.2.3'));
    });

    for (final throws in [false, true]) {
      testWidgets(
        'offers selectable and copyable address after link ${throws ? 'exception' : 'failure'}',
        (tester) async {
          final actions = FakeExternalActions()..canOpenLink = false;
          if (throws) {
            actions.linkError = PlatformException(code: 'unavailable');
          }
          String? copied;
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async {
              if (call.method == 'Clipboard.setData') {
                copied = (call.arguments as Map)['text'] as String;
              }
              return null;
            },
          );
          addTearDown(
            () => tester.binding.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null),
          );
          await tester.pumpWidget(
            _buildTestApp(
              FakePollenRepository()..allergensResult = [makeAllergen()],
              actions: actions,
            ),
          );
          await tester.pumpAndSettle();
          final link = find.text(
            throws ? 'Pošalji povratnu informaciju' : 'Sve aplikacije',
          );
          await tester.ensureVisible(link);
          await tester.tap(link);
          await tester.pumpAndSettle();
          final address = throws ? Links.feedbackEmail : Links.portfolio;
          expect(find.widgetWithText(SelectableText, address), findsOneWidget);
          await tester.tap(find.text('Kopiraj adresu'));
          await tester.pumpAndSettle();
          expect(copied, address);
          expect(find.text('Adresa je kopirana'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('supports narrow layouts and larger text without overflow', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: _buildTestApp(
            FakePollenRepository()..allergensResult = [makeAllergen()],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Politika privatnosti'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
