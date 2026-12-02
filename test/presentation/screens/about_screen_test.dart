// ABOUTME: Verifies About identity, metadata, links and feedback during loading and outages.
// ABOUTME: Exercises selectable and copyable destinations when platform actions fail.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:udahni/core/constants/links.dart';
import 'package:udahni/core/errors/app_error.dart';
import 'package:udahni/core/services/external_actions.dart';
import 'package:udahni/core/services/onboarding_service.dart';
import 'package:udahni/core/theme/app_theme.dart';
import 'package:udahni/presentation/screens/onboarding_screen.dart';
import 'package:udahni/presentation/screens/about_screen.dart';
import 'package:udahni/presentation/viewmodels/home_view_model.dart';

import '../../helpers/fake_external_actions.dart';
import '../../helpers/fake_pollen_repository.dart';
import '../../helpers/test_data.dart';

Widget _buildTestApp(FakePollenRepository repo, {ExternalActions? actions}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => HomeViewModel(pollenRepository: repo)..fetchAllergens(),
      ),
      Provider<ExternalActions>.value(value: actions ?? FakeExternalActions()),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: AboutScreen()),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => rootBundle.evict('assets/government_sources.json'));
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
        await _settleAbout(tester);
        await tester.ensureVisible(find.text('Pošalji povratnu informaciju'));
        await tester.tap(find.text('Pošalji povratnu informaciju'));
        await _settleAbout(tester);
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
      await _settleAbout(tester);

      expect(find.text('Verzija 1.1.0'), findsOneWidget);
    });

    testWidgets(
      'shows identity, information cards, actions and pollen details in order',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          _buildTestApp(
            FakePollenRepository()..allergensResult = [makeAllergen()],
          ),
        );
        await _settleAbout(tester);

        final logo = find.image(const AssetImage('assets/icon/icon.png'));
        final identity = find.ancestor(
          of: logo,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration! as BoxDecoration).gradient != null,
          ),
        );
        expect(identity, findsOneWidget);
        expect(tester.getSize(identity).width, 358);
        final decoration =
            tester.widget<Container>(identity).decoration! as BoxDecoration;
        final gradient = decoration.gradient! as LinearGradient;
        final colors = AppTheme.lightTheme.colorScheme;
        expect(gradient.begin, Alignment.topLeft);
        expect(gradient.end, Alignment.bottomRight);
        expect(gradient.colors, [
          Color.alphaBlend(
            colors.primary.withValues(alpha: 0.12),
            colors.surface,
          ),
          colors.surface,
        ]);
        expect(tester.getSize(logo), const Size(80, 80));
        expect(tester.getCenter(logo).dx, 195);
        var previous = tester.getBottomLeft(logo).dy;
        for (final label in [
          'Udahni',
          'Serbia Open Data',
          'Polen i alergeni u Srbiji',
          'O aplikaciji',
          'Napomena o nezavisnosti',
          'Izvor podataka',
          'SEPA podaci o polenu',
          'Sve aplikacije',
          if (!kIsWeb) 'Oceni aplikaciju',
          'Pošalji povratnu informaciju',
          'Politika privatnosti',
          'Ponovi uvod',
          'Praćeni alergeni',
        ]) {
          final item = find.text(label);
          expect(item, findsOneWidget);
          expect(
            tester.getTopLeft(item).dy,
            greaterThan(previous),
            reason: label,
          );
          previous = tester.getTopLeft(item).dy;
        }
        if (kIsWeb) expect(find.text('Oceni aplikaciju'), findsNothing);
        expect(find.text('Učestalost ažuriranja'), findsNothing);
        expect(find.text('Statistika korišćenja'), findsNothing);
        expect(find.textContaining('Aplikaciju je razvio'), findsNothing);
        expect(find.textContaining('29 mernih stanica'), findsNothing);
        expect(find.textContaining('26 praćenih alergena'), findsNothing);
        expect(
          find.text(
            'Aplikacija prikazuje dnevna merenja koncentracije polena po '
            'mernim stanicama i nedeljne sažetke, na osnovu podataka Agencije '
            'za zaštitu životne sredine (SEPA). '
            'Opis izvornog skupa dostupan je na portalu data.gov.rs.',
          ),
          findsOneWidget,
        );
        final privacyCard = find.ancestor(
          of: find.text('Politika privatnosti'),
          matching: find.byType(Card),
        );
        final replayCard = find.ancestor(
          of: find.text('Ponovi uvod'),
          matching: find.byType(Card),
        );
        expect(
          tester.getSize(replayCard).width,
          tester.getSize(privacyCard).width,
        );
        expect(
          tester.getTopLeft(replayCard).dx,
          tester.getTopLeft(privacyCard).dx,
        );
        expect(
          tester.getTopLeft(replayCard).dy -
              tester.getBottomLeft(privacyCard).dy,
          12,
        );
        expect(
          tester.getTopLeft(find.text('Praćeni alergeni')).dy -
              tester.getBottomLeft(replayCard).dy,
          24,
        );
        expect(
          find.descendant(
            of: replayCard,
            matching: find.byIcon(Icons.replay_outlined),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: replayCard,
            matching: find.byIcon(Icons.chevron_right),
          ),
          findsOneWidget,
        );
        expect(find.text('Kratak vodič kroz aplikaciju'), findsOneWidget);
      },
    );

    testWidgets('replays the actual intro and completes it', (tester) async {
      final service = OnboardingService();
      await service.markOnboardingComplete();
      await service.markScreenVisited(OnboardingService.homeKey);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => HomeViewModel(
                pollenRepository: FakePollenRepository()
                  ..allergensResult = [makeAllergen()],
              )..fetchAllergens(),
            ),
            Provider<OnboardingService>.value(value: service),
          ],
          child: MaterialApp(
            routes: {
              '/': (_) => const Scaffold(body: AboutScreen()),
              '/onboarding': (_) => const OnboardingScreen(),
            },
          ),
        ),
      );
      await _settleAbout(tester);
      final replay = find.widgetWithText(ListTile, 'Ponovi uvod');
      await tester.ensureVisible(replay);
      // The icon area also starts the intro, beyond the text itself.
      await tester.tapAt(tester.getTopLeft(replay) + const Offset(24, 24));
      await _settleAbout(tester);
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('Dobrodošli'), findsOneWidget);
      expect(await service.isOnboardingComplete(), isFalse);
      expect(
        await service.hasVisitedScreen(OnboardingService.homeKey),
        isFalse,
      );
      for (final title in ['Pregled', 'Mapa', 'Moji alergeni']) {
        await tester.tap(find.text('Dalje'));
        await _settleAbout(tester);
        expect(find.text(title), findsOneWidget);
      }
      await tester.tap(find.text('Počni'));
      await _settleAbout(tester);
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(await service.isOnboardingComplete(), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pairs the first two information cards on desktop', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _buildTestApp(
          FakePollenRepository()..allergensResult = [makeAllergen()],
        ),
      );
      await _settleAbout(tester);
      final about = tester.getTopLeft(find.text('O aplikaciji'));
      final independence = tester.getTopLeft(
        find.text('Napomena o nezavisnosti'),
      );
      expect(independence.dx, greaterThan(about.dx));
      expect(independence.dy, about.dy);
      expect(
        tester.getTopLeft(find.text('Izvor podataka')).dy,
        greaterThan(about.dy),
      );
    });
    testWidgets('keeps identity and links available when allergens fail', (
      tester,
    ) async {
      final repo = FakePollenRepository()
        ..allergensError = const NoInternetError();
      await tester.pumpWidget(_buildTestApp(repo));
      await _settleAbout(tester);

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
      await _settleAbout(tester);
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
      await _settleAbout(tester);
      for (final title in [
        if (!kIsWeb) 'Oceni aplikaciju',
        'Sve aplikacije',
        'Politika privatnosti',
        'SEPA podaci o polenu',
        'Pošalji povratnu informaciju',
      ]) {
        final link = find.text(title);
        await tester.ensureVisible(link);
        await tester.tap(link);
        await _settleAbout(tester);
      }
      expect(actions.openedLinks.sublist(0, actions.openedLinks.length - 1), [
        if (!kIsWeb)
          Uri.parse(
            'https://play.google.com/store/apps/details?id=com.serbiaOpenData.udahni',
          ),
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
          await _settleAbout(tester);
          final link = find.text(
            throws ? 'Pošalji povratnu informaciju' : 'Sve aplikacije',
          );
          await tester.ensureVisible(link);
          await tester.tap(link);
          await _settleAbout(tester);
          final address = throws ? Links.feedbackEmail : Links.portfolio;
          expect(find.widgetWithText(SelectableText, address), findsOneWidget);
          await tester.tap(find.text('Kopiraj adresu'));
          await _settleAbout(tester);
          expect(copied, address);
          expect(find.text('Adresa je kopirana'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('supports narrow layouts and larger text without overflow', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        _buildTestApp(
          FakePollenRepository()..allergensResult = [makeAllergen()],
        ),
      );
      await _settleAbout(tester);
      await tester.ensureVisible(find.text('Politika privatnosti'));
      await _settleAbout(tester);
      expect(tester.takeException(), isNull);
    });
  });
}

Future<void> _settleAbout(WidgetTester tester) async {
  await tester.pumpAndSettle();
  if (find.byType(AboutScreen).evaluate().isEmpty) return;
  // Let bundled asset I/O finish, then check a bounded number of frames.
  for (var attempt = 0; attempt < 20; attempt++) {
    await tester.runAsync(() => Future<void>(() {}));
    await tester.pump();
    if (find
        .text('Ova aplikacija ne predstavlja nijedan državni organ.')
        .evaluate()
        .isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
  }
  fail('The bundled government disclaimer did not render after 20 frames.');
}
