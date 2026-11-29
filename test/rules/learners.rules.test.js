// Rules tests for the V2 `learners/**` block (docs/V2-JOURNEYS.md §3.1 shape B).
//
// Run (needs Java + the Firebase CLI):
//   cd test/rules && npm install
//   npm test
//
// These CANNOT run in the environment that wrote them (no Java, no emulator), so
// they are part of the "written, never executed" list in docs/V2-VERIFY-CHECKLIST.md.
const fs = require('fs');
const path = require('path');
const { initializeTestEnvironment, assertFails, assertSucceeds } =
  require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, deleteDoc, deleteField } =
  require('firebase/firestore');

const rules = fs.readFileSync(
  path.join(__dirname, '..', '..', 'firestore.rules'),
  'utf8',
);

const UID = 'learner_1';
const OTHER = 'learner_2';

let env;

before(async function () {
  env = await initializeTestEnvironment({
    projectId: 'mindrace-test',
    firestore: { rules, host: '127.0.0.1', port: 8080 },
  });
});

after(async function () {
  await env.cleanup();
});

function as(uid) {
  return env.authenticatedContext(uid).firestore();
}

function anon() {
  return env.unauthenticatedContext().firestore();
}

// A minimal valid learner document.
function learner(overrides = {}) {
  const now = new Date();
  return {
    uid: UID,
    displayName: 'Asha',
    birthYear: now.getFullYear() - 24,
    declared18On: now,
    declarationVersion: 'adult-declaration-v1',
    createdAt: now,
    ...overrides,
  };
}

async function seedLearner(overrides = {}) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'learners', UID), learner(overrides));
  });
}

describe('learners/{uid}', function () {
  it('a signed-in adult can create their own learner document', async function () {
    await env.clearFirestore();
    await assertSucceeds(setDoc(doc(as(UID), 'learners', UID), learner()));
  });

  it('cannot create a learner document for someone else', async function () {
    await env.clearFirestore();
    await assertFails(setDoc(doc(as(OTHER), 'learners', UID), learner({ uid: UID })));
  });

  it('cannot create one while declaring an age under 18', async function () {
    await env.clearFirestore();
    const minor = learner({ birthYear: new Date().getFullYear() - 16 });
    await assertFails(setDoc(doc(as(UID), 'learners', UID), minor));
  });

  it('cannot back-date the declaration to make it look older', async function () {
    await env.clearFirestore();
    // declared18On must equal request.time exactly, so a client cannot pass a
    // past timestamp it chose.
    const backdated = learner({ declared18On: new Date(2020, 0, 1) });
    await assertFails(setDoc(doc(as(UID), 'learners', UID), backdated));
  });

  it('cannot create without a declaration version', async function () {
    await env.clearFirestore();
    const noVersion = learner();
    delete noVersion.declarationVersion;
    await assertFails(setDoc(doc(as(UID), 'learners', UID), noVersion));
  });

  it('signed-out users can neither read nor write', async function () {
    await seedLearner();
    await assertFails(getDoc(doc(anon(), 'learners', UID)));
    await assertFails(
      setDoc(doc(anon(), 'learners', OTHER), learner({ uid: OTHER })),
    );
  });

  it('another learner cannot read the document', async function () {
    await seedLearner();
    await assertFails(getDoc(doc(as(OTHER), 'learners', UID)));
  });

  it('the owner can update the goal fields', async function () {
    await seedLearner();
    await assertSucceeds(
      updateDoc(doc(as(UID), 'learners', UID), {
        goalId: 'police_constable',
        goalStartedOn: '20261129',
        targetDateKey: '20270601',
      }),
    );
  });

  it('the owner CANNOT rewrite the 18+ declaration', async function () {
    await seedLearner();
    await assertFails(
      updateDoc(doc(as(UID), 'learners', UID), {
        declarationVersion: 'adult-declaration-v0-lenient',
      }),
    );
    await assertFails(
      updateDoc(doc(as(UID), 'learners', UID), {
        birthYear: new Date().getFullYear() - 40,
      }),
    );
    await assertFails(
      updateDoc(doc(as(UID), 'learners', UID), { declared18On: new Date(2020, 0, 1) }),
    );
  });

  it('the owner cannot write a field outside the allow-list', async function () {
    await seedLearner();
    await assertFails(
      updateDoc(doc(as(UID), 'learners', UID), { coins: 999999 }),
    );
  });

  it('the owner can delete their document (DPDP erasure)', async function () {
    await seedLearner();
    await assertSucceeds(deleteDoc(doc(as(UID), 'learners', UID)));
  });
});

describe('learners/{uid}/topicStats/{topicId}', function () {
  const path = (db, topic = 'arith_basic') =>
    doc(db, 'learners', UID, 'topicStats', topic);

  it('the owner can create a counter that is internally consistent', async function () {
    await seedLearner();
    await assertSucceeds(
      setDoc(path(as(UID)), { attempts: 10, correct: 6, updatedAt: new Date() }),
    );
  });

  it('cannot create correct > attempts', async function () {
    await seedLearner();
    await assertFails(
      setDoc(path(as(UID)), { attempts: 4, correct: 9, updatedAt: new Date() }),
    );
  });

  it('cannot create negative counters', async function () {
    await seedLearner();
    await assertFails(
      setDoc(path(as(UID)), { attempts: -1, correct: 0, updatedAt: new Date() }),
    );
  });

  it('a counter may grow', async function () {
    await seedLearner();
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(path(ctx.firestore()), {
        attempts: 10,
        correct: 6,
        updatedAt: new Date(),
      });
    });
    // Exactly one more attempt and one more correct: the only shape a single
    // answer can produce.
    await assertSucceeds(
      updateDoc(path(as(UID)), { attempts: 11, correct: 7, updatedAt: new Date() }),
    );
  });

  it('a counter may NOT shrink — readiness cannot be un-earned by the client', async function () {
    await seedLearner();
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(path(ctx.firestore()), {
        attempts: 10,
        correct: 6,
        updatedAt: new Date(),
      });
    });
    // attempts must move by EXACTLY one: 10 -> 2 and 10 -> 11 are both refused
    // (the second because correct went DOWN, the first because attempts jumped).
    await assertFails(
      updateDoc(path(as(UID)), { attempts: 2, correct: 6, updatedAt: new Date() }),
    );
    await assertFails(
      updateDoc(path(as(UID)), { attempts: 11, correct: 1, updatedAt: new Date() }),
    );
  });

  it('another learner cannot read or write the counter', async function () {
    await seedLearner();
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(path(ctx.firestore()), {
        attempts: 10,
        correct: 6,
        updatedAt: new Date(),
      });
    });
    await assertFails(getDoc(path(as(OTHER))));
    await assertFails(
      updateDoc(path(as(OTHER)), { attempts: 11, correct: 7, updatedAt: new Date() }),
    );
  });

  it('removing a counter field is refused (a counter is not patchable into a reset)', async function () {
    await seedLearner();
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(path(ctx.firestore()), {
        attempts: 10,
        correct: 6,
        updatedAt: new Date(),
      });
    });
    // Deleting `correct` would leave the counter without its numerator; the rules
    // require it as an int on every write.
    await assertFails(updateDoc(path(as(UID)), { correct: deleteField() }));
  });
});
