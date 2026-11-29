import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/goal_interest_repository.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers/app_providers.dart';
import '../data/goal_pack_repository.dart';
import '../domain/goal_content.dart';
import '../domain/goal_pack.dart';

/// Pack loader, wired to the existing content source (offline-only today).
final Provider<GoalPackRepository> goalPackRepositoryProvider =
    Provider<GoalPackRepository>((ref) {
  return GoalPackRepository(remote: ref.watch(contentSourceProvider));
});

/// The catalogue for the goal picker.
///
/// Returns an empty catalogue when the flavor has no goal packs, so a school
/// build renders "no goals" rather than a broken screen — and so the widget can
/// be tested in the `school` flavor (docs/V2-FLAVORS.md §5).
final FutureProvider<GoalCatalogue> goalCatalogueProvider =
    FutureProvider<GoalCatalogue>((ref) async {
  if (!AppConfig.goalPacksEnabled) return GoalCatalogue.empty;
  return ref.watch(goalPackRepositoryProvider).loadCatalogue();
});

/// One selected pack's metadata.
final FutureProviderFamily<GoalPack?, String> goalPackProvider =
    FutureProvider.family<GoalPack?, String>((ref, String goalId) {
  if (!AppConfig.goalPacksEnabled) return null;
  return ref.watch(goalPackRepositoryProvider).loadPack(goalId);
});

/// One selected pack's content, drafts included only when the flag allows.
final FutureProviderFamily<GoalContent, String> goalContentProvider =
    FutureProvider.family<GoalContent, String>((ref, String goalId) async {
  if (!AppConfig.goalPacksEnabled) return GoalContent.empty;
  return ref.watch(goalPackRepositoryProvider).loadContent(
        goalId,
        includeDrafts: AppConfig.showDraftQuestions,
      );
});

/// The "tell me when this is ready" writer. Cheap to construct and stateless, so a
/// plain Provider is enough; a test can override it with a fake.
final Provider<GoalInterestRepository> goalInterestRepositoryProvider =
    Provider<GoalInterestRepository>((ref) => GoalInterestRepository());
