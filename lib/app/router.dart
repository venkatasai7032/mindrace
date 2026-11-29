import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/route_error_screen.dart';
import '../features/auth/domain/app_session.dart';
import '../features/auth/presentation/session_provider.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/games/presentation/games_screen.dart';
import '../features/goal/presentation/goal_picker_screen.dart';
import '../features/goal/presentation/goal_plan_screen.dart';
import '../features/goal/presentation/goal_session_screen.dart';
import '../features/goal/presentation/placement_screen.dart';
import '../features/learner/presentation/adult_declaration_screen.dart';
import '../features/mastery/presentation/readiness_screen.dart';
import '../features/mock/presentation/mock_screen.dart';
import '../features/games/presentation/play/memory_game_screen.dart';
import '../features/games/presentation/play/quick_maths_screen.dart';
import '../features/games/presentation/play/sequence_game_screen.dart';
import '../features/learn/presentation/learn_screen.dart';
import '../features/learn/presentation/revision_screen.dart';
import '../features/onboarding/presentation/add_child_screen.dart';
import '../features/onboarding/presentation/adult_check_screen.dart';
import '../features/onboarding/presentation/audience_gate_screen.dart';
import '../features/onboarding/presentation/consent_screen.dart';
import '../features/onboarding/presentation/how_it_works_screen.dart';
import '../features/onboarding/presentation/set_pin_screen.dart';
import '../features/onboarding/presentation/sign_in_screen.dart';
import '../features/onboarding/presentation/sign_up_screen.dart';
import '../features/onboarding/presentation/welcome_screen.dart';
import '../features/profile/presentation/me_screen.dart';
import '../features/profile/presentation/privacy_screen.dart';
import '../features/profile/presentation/help_screen.dart';
import '../features/profile/presentation/settings_screen.dart';
import '../features/quiz/presentation/quiz_screen.dart';
import '../features/shell/presentation/app_shell.dart';
import '../features/track/presentation/tasks_screen.dart';
import '../features/track/presentation/track_screen.dart';

const String routeSplash = '/splash';
const String routeWelcome = '/welcome';
const String routeAudience = '/audience';
const String routeSignIn = '/sign-in';
const String routeSignUp = '/sign-up';
const String routeAdultCheck = '/adult-check';
const String routeConsent = '/consent';
const String routeSetPin = '/set-pin';
const String routeHowItWorks = '/how-it-works';
const String routeAddChild = '/add-child';
const String routeTrack = '/track';
const String routeLearn = '/learn';
const String routeRace = '/race';
const String routePlay = '/play';
const String routeMe = '/me';

// ------------------------------------------------------------------- V2 (goals)
// The goal flow is registered unconditionally; each screen checks the flavour
// gate and renders an honest "no goals in this build" state in the school
// flavor (docs/V2-FLAVORS.md §5 — flavor-dependent widgets take the decision as
// data so both flavors can be tested from one suite).
/// The goal picker, nested under Me -> full path `/me/goal`. Kept as a
/// constant so a caller can navigate by string (`context.push(routeGoal)`).
const String routeGoal = '/me/goal';

const Set<String> _authRoutes = <String>{
  routeWelcome,
  routeAudience,
  routeSignIn,
  routeSignUp,
};

/// Onboarding screens (bounced to /track once onboarding is complete).
const Set<String> _onboardingRoutes = <String>{
  routeAdultCheck,
  routeConsent,
  routeSetPin,
  routeHowItWorks,
  routeAddChild,
};

/// The single router for the app.
///
/// One redirect function encodes the whole onboarding gate:
/// splash → welcome → adult check → consent → PIN → how it works → add child → track.
final Provider<GoRouter> routerProvider = Provider<GoRouter>((ref) {
  final ValueNotifier<AsyncValue<AppSession>> refresh =
      ValueNotifier<AsyncValue<AppSession>>(const AsyncValue<AppSession>.loading());

  ref.listen<AsyncValue<AppSession>>(
    sessionProvider,
    (AsyncValue<AppSession>? previous, AsyncValue<AppSession> next) {
      refresh.value = next;
    },
    fireImmediately: true,
  );

  final GoRouter router = GoRouter(
    initialLocation: routeSplash,
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) => computeRedirect(
      sessionAsync: ref.read(sessionProvider),
      location: state.matchedLocation,
    ),
    routes: <RouteBase>[
      GoRoute(path: routeSplash, builder: (context, state) => const SplashScreen()),
      GoRoute(path: routeWelcome, builder: (context, state) => const WelcomeScreen()),
      // V2.6: the 18+ self-serve declaration. Registered unconditionally so the
      // path is stable, but the screen renders a disabled state while
      // AppConfig.selfServeLearnerEnabled is false — a deep link cannot create an
      // adult account in the Kids build.
      GoRoute(
        path: AdultDeclarationScreen.routeName,
        builder: (context, state) => const AdultDeclarationScreen(),
      ),
      GoRoute(
        path: routeAudience,
        builder: (context, state) => const AudienceGateScreen(),
      ),
      GoRoute(path: routeSignIn, builder: (context, state) => const SignInScreen()),
      GoRoute(path: routeSignUp, builder: (context, state) => const SignUpScreen()),
      GoRoute(
        path: routeAdultCheck,
        builder: (context, state) => const AdultCheckScreen(),
      ),
      GoRoute(path: routeConsent, builder: (context, state) => const ConsentScreen()),
      GoRoute(path: routeSetPin, builder: (context, state) => const SetPinScreen()),
      GoRoute(
        path: routeHowItWorks,
        builder: (context, state) => const HowItWorksScreen(),
      ),
      GoRoute(path: routeAddChild, builder: (context, state) => const AddChildScreen()),
      StatefulShellRoute.indexedStack(
        builder: (
          BuildContext context,
          GoRouterState state,
          StatefulNavigationShell navigationShell,
        ) =>
            AppShell(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: routeTrack,
                builder: (context, state) => const TrackScreen(),
                routes: <RouteBase>[
                  // Nested on purpose: the bottom bar stays visible while the
                  // child ticks habits, and back returns to Track.
                  GoRoute(
                    path: 'tasks',
                    builder: (context, state) => const DailyTasksScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: routeLearn,
                builder: (context, state) => const LearnScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'revision',
                    builder: (context, state) => const RevisionScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: routeRace, builder: (context, state) => const QuizScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: routePlay,
                builder: (context, state) => const GamesScreen(),
                routes: <RouteBase>[
                  // Nested so the bottom bar stays and back returns to the hub.
                  GoRoute(
                    path: 'memory',
                    builder: (context, state) => const MemoryGameScreen(),
                  ),
                  GoRoute(
                    path: 'sequence',
                    builder: (context, state) => const SequenceGameScreen(),
                  ),
                  GoRoute(
                    path: 'quick-maths',
                    builder: (context, state) => const QuickMathsScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: routeMe,
                builder: (context, state) => const MeScreen(),
                routes: <RouteBase>[
                  // V2: the goal picker lives under Me so the five-tab shell and
                  // every existing route keep their shape (no sixth tab on a
                  // 360 dp screen).
                  GoRoute(
                    path: 'goal',
                    builder: (BuildContext context, GoRouterState state) =>
                        const GoalPickerScreen(),
                    routes: <RouteBase>[
                      GoRoute(
                        path: GoalPlanScreen.routeName,
                        builder: (BuildContext context, GoRouterState state) =>
                            const GoalPlanScreen(),
                        routes: <RouteBase>[
                          GoRoute(
                            path: PlacementScreen.routeName,
                            builder:
                                (BuildContext context, GoRouterState state) =>
                                    const PlacementScreen(),
                          ),
                          GoRoute(
                            path: MockScreen.routeName,
                            builder:
                                (BuildContext context, GoRouterState state) =>
                                    const MockScreen(),
                          ),
                          GoRoute(
                            path: GoalSessionScreen.routeName,
                            builder:
                                (BuildContext context, GoRouterState state) =>
                                    const GoalSessionScreen(),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'help',
                    builder: (BuildContext context, GoRouterState state) =>
                        const HelpScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    builder: (context, state) => const SettingsScreen(),
                  ),
                  GoRoute(
                    path: 'readiness',
                    builder: (BuildContext context, GoRouterState state) =>
                        const ReadinessScreen(),
                  ),
                  GoRoute(
                    path: 'privacy',
                    builder: (context, state) => const PrivacyScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (BuildContext context, GoRouterState state) => const RouteErrorScreen(),
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });

  return router;
});

/// Pure onboarding gate. Unit-tested in `test/router_redirect_test.dart`, so a
/// routing regression is caught without booting Firebase.
String? computeRedirect({
  required AsyncValue<AppSession> sessionAsync,
  required String location,
}) {
  // 1) Still booting (or Firebase failed): stay on splash.
  if (sessionAsync.isLoading || sessionAsync.hasError || !sessionAsync.hasValue) {
    return location == routeSplash ? null : routeSplash;
  }

  final AppSession session = sessionAsync.requireValue;

  // 2) Not signed in: only the public auth screens are reachable.
  if (!session.isSignedIn) {
    return _authRoutes.contains(location) ? null : routeWelcome;
  }

  // 3) Signed in but no parent document yet (abandoned before the adult check).
  if (!session.isAdultChecked) {
    return location == routeAdultCheck ? null : routeAdultCheck;
  }

  // 4) Consent (or a newer consent version) is required.
  if (!session.hasConsent) {
    return location == routeConsent ? null : routeConsent;
  }

  // 5) Parent PIN.
  if (!session.hasPin) {
    return location == routeSetPin ? null : routeSetPin;
  }

  // 6) At least one racer, with a short explainer first.
  if (!session.hasChild) {
    final bool allowed = location == routeAddChild || location == routeHowItWorks;
    return allowed ? null : routeHowItWorks;
  }

  // 7) Fully onboarded: bounce any leftover onboarding route to Track.
  if (location == routeSplash ||
      location == routeWelcome ||
      _authRoutes.contains(location) ||
      _onboardingRoutes.contains(location)) {
    return routeTrack;
  }

  return null;
}
