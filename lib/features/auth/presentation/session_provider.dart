import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../domain/app_session.dart';
import '../domain/app_user.dart';
import '../domain/child_profile.dart';
import '../domain/parent_profile.dart';

/// The one stream the router listens to.
///
/// Cost: one Firestore document listener per signed-in session. When the user
/// signs out, the inner subscription is torn down by `asyncExpand`.
final StreamProvider<AppSession> sessionProvider = StreamProvider<AppSession>(
  (ref) {
    final FirebaseAuth auth = ref.watch(firebaseAuthProvider);
    final FirebaseFirestore db = ref.watch(firestoreProvider);

    return auth.authStateChanges().asyncExpand((User? user) {
      if (user == null) {
        return Stream<AppSession>.value(const AppSession.signedOut());
      }
      return db
          .collection('parents')
          .doc(user.uid)
          .snapshots()
          .map((DocumentSnapshot<Map<String, dynamic>> snapshot) {
        return AppSession(
          user: AppUser(
            uid: user.uid,
            email: user.email ?? '',
            emailVerified: user.emailVerified,
          ),
          parent: snapshot.exists ? ParentProfile.fromDoc(snapshot) : null,
        );
      });
    });
  },
);

/// The signed-in family's racers (0-3 documents).
final StreamProvider<List<ChildProfile>> childrenProvider =
    StreamProvider<List<ChildProfile>>((ref) {
  final AppSession? session = ref.watch(sessionProvider).value;
  final String? uid = session?.user?.uid;
  if (uid == null) {
    return Stream<List<ChildProfile>>.value(const <ChildProfile>[]);
  }
  return ref.watch(childRepositoryProvider).watchChildren(uid);
});

/// The racer currently displayed (respects the parent's last selection).
final Provider<ChildProfile?> activeChildProvider = Provider<ChildProfile?>((ref) {
  final List<ChildProfile> children = ref.watch(childrenProvider).value ?? const <ChildProfile>[];
  if (children.isEmpty) return null;
  final String? wanted = ref.watch(sessionProvider).value?.parent?.activeChildId;
  if (wanted == null) return children.first;
  for (final ChildProfile child in children) {
    if (child.childId == wanted) return child;
  }
  return children.first;
});
