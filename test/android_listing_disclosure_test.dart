// ABOUTME: Checks the Serbian Play listing against the disclosure bundled in the app.
// ABOUTME: Runs offline together with the reachable About-screen test before Android builds.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Serbian full description discloses independence and official sources',
    () {
      const disclaimer = 'Ova aplikacija ne predstavlja nijedan državni organ.';
      final manifest =
          jsonDecode(File('assets/government_sources.json').readAsStringSync())
              as Map<String, dynamic>;
      expect(manifest['disclaimer'], disclaimer);
      final sources = manifest['sources'] as List<dynamic>;
      expect(sources, isNotEmpty);

      final description = File(
        'aso/sr-full-description.txt',
      ).readAsStringSync().replaceAll('\r\n', '\n').trimRight();
      expect(description.length, lessThanOrEqualTo(4000));
      final firstParagraph = description.split(RegExp(r'\n[ \t]*\n')).first;
      final sentence = RegExp(
        r'(?:^|[.!?]\s+)' + RegExp.escape(disclaimer) + r'(?=\s|$)',
      );
      expect(
        firstParagraph,
        matches(sentence),
        reason:
            'Put the full independence disclaimer in the first paragraph of '
            'aso/sr-full-description.txt.',
      );

      final listedUrls = RegExp(
        r'https://[^\s<>]+',
      ).allMatches(description).map((match) => match.group(0)).toSet();
      for (final source in sources.cast<Map<String, dynamic>>()) {
        final url = source['url'] as String;
        final uri = Uri.parse(url);
        expect(uri.scheme, 'https');
        expect(uri.host, isNotEmpty);
        expect((source['label'] as String).trim(), isNotEmpty);
        expect(
          listedUrls,
          contains(url),
          reason:
              'Include this official source in aso/sr-full-description.txt.',
        );
      }
    },
  );
}
