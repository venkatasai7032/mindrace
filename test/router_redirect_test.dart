import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/app/router.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/auth/domain/app_session.dart';
import 'package:mindrace/features/auth/domain/app_user.dart';
import 'package:mindrace/features/auth/domain/parent_profile.dart';

const AppUser _user = AppUser(uid: 'u1', email: 'parent@mindrace.in', emailVerified: true);

ParentProfile _parent({
  bool consent = true,
  bool pin = true,
  List<String> children = const <String>['c1'],
}) {
  return ParentProfile(
    uid: 'u1',
    email: 'parent@mindrace.in',
    displayName: 'Ravi',
    birthYear: 1988,
    childIds: children,
    consentVersion: consent ? AppConfig.consentVersion : null,
    consentAt: consent ? DateTime.utc(2026, 11, 20) : null,
    consentId: consent ? 'cs_1' : null,
    pinSet: pin,
  );
}

String? redirectFor(AsyncValue<AppSession> session, String location) =>
    computeRedirect(sessionAsync: session, location: location);

void main() {
  group('boot / signed out', () {
    test('loading stays on splash', () {
      expect(redirectFor(const AsyncValue<AppSession>.loading(), '/splash'), isNull);
      expect(redirectFor(const AsyncValue<AppSession>.loading(), '/track'), '/splash');
    });

    test('signed out can see auth screens', () {
      const AsyncValue<AppSession> session = AsyncValue<AppSession>.data(AppSession.signedOut());
      expect(redirectFor(session, '/welcome'), isNull);
      expect(redirectFor(session, '/sign-up'), isNull);
      expect(redirectFor(session, '/track'), '/welcome');
      expect(redirectFor(session, '/consent'), '/welcome');
      // Splash is only a loader: a signed-out user must not be parked there.
      expect(redirectFor(session, '/splash'), '/welcome');
    });
  });

  group('onboarding gate', () {
    test('no parent document -> adult check', () {
      final AsyncValue<AppSession> session =
          AsyncValue<AppSession>.data(const AppSession(user: _user));
      expect(redirectFor(session, '/adult-check'), isNull);
      expect(redirectFor(session, '/consent'), '/adult-check');
    });

    test('no consent -> consent screen only', () {
      final AsyncValue<AppSession> session = AsyncValue<AppSession>.data(
        AppSession(user: _user, parent: _parent(consent: false)),
      );
      expect(redirectFor(session, '/consent'), isNull);
      expect(redirectFor(session, '/set-pin'), '/consent');
      expect(redirectFor(session, '/track'), '/consent');
    });

    test('no pin -> pin screen only', () {
      final AsyncValue<AppSession> session = AsyncValue<AppSession>.data(
        AppSession(user: _user, parent: _parent(pin: false)),
      );
      expect(redirectFor(session, '/set-pin'), isNull);
      expect(redirectFor(session, '/add-child'), '/set-pin');
    });

    test('no child -> how it works / add child', () {
      final AsyncValue<AppSession> session = AsyncValue<AppSession>.data(
        AppSession(user: _user, parent: _parent(children: const <String>[])),
      );
      expect(redirectFor(session, '/how-it-works'), isNull);
      expect(redirectFor(session, '/add-child'), isNull);
      expect(redirectFor(session, '/track'), '/how-it-works');
    });
  });

  group('fully onboarded', () {
    test('track is reachable and onboarding bounces back', () {
      final AsyncValue<AppSession> session = AsyncValue<AppSession>.data(
        AppSession(user: _user, parent: _parent()),
      );
      expect(redirectFor(session, '/track'), isNull);
      expect(redirectFor(session, '/me/settings'), isNull);
      expect(redirectFor(session, '/welcome'), '/track');
      expect(redirectFor(session, '/consent'), '/track');
      expect(redirectFor(session, '/add-child'), '/track');
    });

    test('an older consent version forces re-consent', () {
      final ParentProfile stale = ParentProfile(
        uid: 'u1',
        email: 'parent@mindrace.in',
        displayName: 'Ravi',
        birthYear: 1988,
        childIds: const <String>['c1'],
        consentVersion: '2025-01-01',
        consentAt: DateTime.utc(2025, 1, 1),
        consentId: 'cs_old',
        pinSet: true,
      );
      final AsyncValue<AppSession> session =
          AsyncValue<AppSession>.data(AppSession(user: _user, parent: stale));
      expect(redirectFor(session, '/track'), '/consent');
    });
  });
}
