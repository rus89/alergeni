// ABOUTME: External links shown to the user from settings and about screens.
// ABOUTME: Centralised so URLs aren't scattered across UI code.

class Links {
  static const String portfolio =
      'https://rus89.github.io/serbia-open-data-website/';
  static const String privacyPolicy = '${portfolio}privacy.html';
  static const String feedbackEmail = 'serbiaopendataapps@gmail.com';
  static const String playStore =
      'https://play.google.com/store/apps/details?id=com.serbiaOpenData.udahni';
  static const String pollenSource =
      'https://data.gov.rs/sr/datasets/polen-api/';

  static Uri feedback({String? version}) => Uri(
    scheme: 'mailto',
    path: feedbackEmail,
    query:
        'subject=${Uri.encodeComponent('Udahni — povratne informacije')}'
        '&body=${Uri.encodeComponent('Aplikacija: Udahni${version == null ? '' : '\nVerzija: $version'}\n\n')}',
  );
}
