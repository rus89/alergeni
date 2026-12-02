// ABOUTME: Loads the bundled government disclaimer and official source destinations.
// ABOUTME: Keeps About attribution available without a network request.

import 'dart:convert';

import 'package:flutter/services.dart';

class GovernmentSources {
  GovernmentSources({required this.disclaimer, required this.sources});

  final String disclaimer;
  final List<({String label, String url})> sources;

  static Future<GovernmentSources> load() async {
    final data =
        jsonDecode(
              await rootBundle.loadString('assets/government_sources.json'),
            )
            as Map<String, dynamic>;
    return GovernmentSources(
      disclaimer: data['disclaimer'] as String,
      sources: [
        for (final source in data['sources'] as List)
          (label: source['label'] as String, url: source['url'] as String),
      ],
    );
  }
}
