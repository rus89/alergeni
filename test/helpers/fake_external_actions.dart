// ABOUTME: Hand-written fake for ExternalActions used in widget tests.
// ABOUTME: Records call counts so tests can assert tap handlers wire to the right action.

import 'package:udahni/core/services/external_actions.dart';

class FakeExternalActions implements ExternalActions {
  final List<Uri> openedLinks = [];
  bool canOpenLink = true;
  Object? linkError;
  int requestAppReviewCallCount = 0;

  @override
  Future<bool> openLink(Uri uri) async {
    openedLinks.add(uri);
    if (linkError != null) throw linkError!;
    return canOpenLink;
  }

  @override
  Future<void> requestAppReview() async {
    requestAppReviewCallCount++;
  }
}
