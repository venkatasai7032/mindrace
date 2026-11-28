import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/child_repository.dart';
import '../../features/auth/data/parent_repository.dart';
import '../services/prefs_service.dart';
import '../services/secure_pin_store.dart';

/// Injected in `bootstrap()` via `ProviderScope.overrides` — never throw at
/// runtime in production, only in tests that forgot to override.
final Provider<PrefsService> prefsServiceProvider = Provider<PrefsService>(
  (ref) => throw UnimplementedError('PrefsService must be overridden at bootstrap'),
);

final Provider<SecurePinStore> securePinStoreProvider = Provider<SecurePinStore>(
  (ref) => SecurePinStore(),
);

final Provider<FirebaseAuth> firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final Provider<FirebaseFirestore> firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

final Provider<AuthRepository> authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(firebaseAuthProvider)),
);

final Provider<ParentRepository> parentRepositoryProvider = Provider<ParentRepository>(
  (ref) => ParentRepository(ref.watch(firestoreProvider)),
);

final Provider<ChildRepository> childRepositoryProvider = Provider<ChildRepository>(
  (ref) => ChildRepository(ref.watch(firestoreProvider)),
);
