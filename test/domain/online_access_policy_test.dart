import 'package:bookshelf/domain/models/online_access_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('allows only when both global and source switches are enabled', () {
    for (final global in [false, true]) {
      for (final source in [false, true]) {
        final policy = OnlineAccessPolicy(
          onlineLookupEnabled: global,
          sourceSettings: {'open_library': source},
        );
        expect(policy.canUse('open_library'), global && source);
      }
    }
  });
}
