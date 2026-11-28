/**
 * Firestore security-rule tests (Phase 7).
 *
 * These are the rules that protect money, so they get the same treatment as the
 * Dart engines: an executable specification.
 *
 * Run them on your laptop (needs Java 11+ for the emulator):
 *
 *   cd test/rules && npm install
 *   firebase emulators:exec --only firestore --project mindrace-test "npm test"
 *
 * They are NOT run by `flutter test` and were NOT run in the build sandbox used
 * to write them (no Java there) — so treat the first run as a review, not a
 * rubber stamp.
 */
const fs = require('fs');
const path = require('path');
const assert = require('assert');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  setDoc,
  updateDoc,
  getDoc,
  deleteDoc,
  serverTimestamp,
} = require('firebase/firestore');

const PARENT = 'parent_1';
const CHILD = 'child_1';
const DATE = '20261128';
const LAP_ID = `${CHILD}_${DATE}`;

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'mindrace-test',
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8'),
    },
  });
});

after(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  // Seed the parent, the child and a valid lap with the admin context so the
  // per-test writes start from a believable world.
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'parents', PARENT), { parentUid: PARENT, email: 'p@x.com' });
    await setDoc(doc(db, 'parents', PARENT, 'children', CHILD), {
      parentUid: PARENT,
      nickname: 'Racer',
      classLevel: 7,
      medium: 'te',
      avatarId: 'av_puli',
      xp: 100,
      coins: 300,
      level: 1,
      streak: { current: 3, longest: 5, lastLapDateKey: '20261127', passes: 0 },
      stats: { laps: 2, quizzesCompleted: 1, gamesPlayed: 1 },
      createdAt: new Date(),
      updatedAt: new Date(),
    });
    await setDoc(doc(db, 'laps', LAP_ID), {
      lapId: LAP_ID,
      parentUid: PARENT,
      childId: CHILD,
      dateKey: DATE,
      classLevel: 7,
      medium: 'te',
      tasks: { ids: ['t1', 't2', 't3'], completedIds: [], points: 0 },
      quiz: { status: 'not_started', score: 0, correctCount: 0, settled: false },
      game: { status: 'not_started', sessions: 0, paidKinds: [], bestScore: 0 },
      practiceXp: 0,
      status: 'open',
      bonusAwarded: false,
      xpEarned: 0,
      coinsEarned: 0,
      createdAt: new Date(),
      updatedAt: new Date(),
    });
  });
});

function childRef(db) {
  return doc(db, 'parents', PARENT, 'children', CHILD);
}

function lapRef(db) {
  return doc(db, 'laps', LAP_ID);
}

function eventRef(db, id) {
  return doc(db, 'pointEvents', id);
}

function ledgerLine(kind, refId, xp, coins) {
  return {
    eventId: `${CHILD}_${DATE}_${kind}_${refId}`,
    parentUid: PARENT,
    childId: CHILD,
    dateKey: DATE,
    kind,
    refId,
    xp,
    coins,
    streakDay: 3,
    source: 'client_txn',
    createdAt: serverTimestamp(),
  };
}

describe('pointEvents — the earn table', () => {
  it('accepts a task line at 10 XP / 5 coins', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      setDoc(eventRef(db, `${CHILD}_${DATE}_task_t1`), ledgerLine('task', 't1', 10, 5)),
    );
  });

  it('rejects a task line with inflated amounts', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertFails(
      setDoc(eventRef(db, `${CHILD}_${DATE}_task_t1`), ledgerLine('task', 't1', 999, 5)),
    );
  });

  it('accepts quiz, game and practice kinds at their exact amounts', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      setDoc(eventRef(db, `${CHILD}_${DATE}_quiz_answer_q1`), ledgerLine('quiz_answer', 'q1', 40, 2)),
    );
    await assertSucceeds(
      setDoc(eventRef(db, `${CHILD}_${DATE}_game_played_memory`), ledgerLine('game_played', 'memory', 15, 10)),
    );
    await assertSucceeds(
      setDoc(eventRef(db, `${CHILD}_${DATE}_practice_m1`), ledgerLine('practice', 'm1', 2, 0)),
    );
  });

  it('rejects a quiz answer at the wrong coin amount', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertFails(
      setDoc(eventRef(db, `${CHILD}_${DATE}_quiz_answer_q1`), ledgerLine('quiz_answer', 'q1', 40, 20)),
    );
  });

  it('allows exactly one negative line: the Pit Stop Pass', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      setDoc(
        eventRef(db, `${CHILD}_${DATE}_pass_purchase_pitstop`),
        ledgerLine('pass_purchase', 'pitstop', 0, -150),
      ),
    );
    await assertFails(
      setDoc(
        eventRef(db, `${CHILD}_${DATE}_pass_purchase_pitstop2`),
        ledgerLine('pass_purchase', 'pitstop2', 0, -50),
      ),
    );
  });

  it('is append-only', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      setDoc(eventRef(db, `${CHILD}_${DATE}_task_t1`), ledgerLine('task', 't1', 10, 5)),
    );
    await assertFails(
      updateDoc(eventRef(db, `${CHILD}_${DATE}_task_t1`), { xp: 50 }),
    );
  });

  it('cannot write into another parent’s ledger', async () => {
    const db = testEnv.authenticatedContext('someone_else').firestore();
    await assertFails(
      setDoc(eventRef(db, `${CHILD}_${DATE}_task_t1`), ledgerLine('task', 't1', 10, 5)),
    );
  });
});

describe('children — counters and the coin burn', () => {
  it('lets a task award raise xp and coins within the per-write ceiling', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      updateDoc(childRef(db), { xp: 110, coins: 305, updatedAt: serverTimestamp() }),
    );
  });

  it('rejects a jump beyond one award', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertFails(
      updateDoc(childRef(db), { xp: 1000, updatedAt: serverTimestamp() }),
    );
  });

  it('allows the Pit Stop Pass burn: −150 coins with +1 pass', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      updateDoc(childRef(db), {
        coins: 150,
        streak: { current: 3, longest: 5, lastLapDateKey: '20261127', passes: 1 },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects any other coin decrease', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertFails(
      updateDoc(childRef(db), {
        coins: 200,
        streak: { current: 3, longest: 5, lastLapDateKey: '20261127', passes: 1 },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('never lets passes exceed two', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertFails(
      updateDoc(childRef(db), {
        streak: { current: 3, longest: 5, lastLapDateKey: '20261127', passes: 3 },
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('laps — quiz, games and practice caps', () => {
  it('accepts one quiz answer within the segment ceiling', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      updateDoc(lapRef(db), {
        quiz: { status: 'not_started', score: 40, correctCount: 1, settled: false },
        xpEarned: 40,
        coinsEarned: 2,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects a quiz score jump bigger than one hard answer', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertFails(
      updateDoc(lapRef(db), {
        quiz: { status: 'not_started', score: 600, correctCount: 15, settled: false },
        xpEarned: 40,
        coinsEarned: 2,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('only settles a finished ladder', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertFails(
      updateDoc(lapRef(db), {
        quiz: { status: 'not_started', score: 0, correctCount: 0, settled: true },
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(lapRef(db), {
        quiz: { status: 'finished', score: 0, correctCount: 0, settled: true },
        xpEarned: 10,
        coinsEarned: 15,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('caps paid game kinds at two and keeps the whitelist', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      updateDoc(lapRef(db), {
        game: {
          status: 'done',
          sessions: 1,
          paidKinds: ['memory'],
          bestScore: 60,
        },
        xpEarned: 15,
        coinsEarned: 10,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(lapRef(db), {
        game: {
          status: 'done',
          sessions: 2,
          paidKinds: ['chess'],
          bestScore: 60,
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('caps practice XP at 40 a day', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      updateDoc(lapRef(db), { practiceXp: 2, xpEarned: 2, updatedAt: serverTimestamp() }),
    );
    await assertFails(
      updateDoc(lapRef(db), { practiceXp: 42, xpEarned: 42, updatedAt: serverTimestamp() }),
    );
  });
});

describe('srs — spaced repetition documents', () => {
  it('accepts a first review with sane bounds', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(
      setDoc(doc(db, 'parents', PARENT, 'children', CHILD, 'srs', 'm1'), {
        cardId: 'm1',
        dueDateKey: '20261129',
        intervalDays: 1,
        reps: 1,
        lapses: 0,
        ease: 2.5,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects an ease factor outside SM-2 range', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertFails(
      setDoc(doc(db, 'parents', PARENT, 'children', CHILD, 'srs', 'm2'), {
        cardId: 'm2',
        dueDateKey: '20261129',
        intervalDays: 1,
        reps: 1,
        lapses: 0,
        ease: 9.0,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects a second review that skips a rep', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    const ref = doc(db, 'parents', PARENT, 'children', CHILD, 'srs', 'm1');
    await assertSucceeds(
      setDoc(ref, {
        cardId: 'm1',
        dueDateKey: '20261129',
        intervalDays: 1,
        reps: 1,
        lapses: 0,
        ease: 2.5,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(ref, {
        dueDateKey: '20261207',
        intervalDays: 8,
        reps: 5,
        lapses: 0,
        ease: 2.5,
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('reads', () => {
  it('a parent can read their own child, not the ledger of another', async () => {
    const mine = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(getDoc(childRef(mine)));

    const other = testEnv.authenticatedContext('someone_else').firestore();
    await assertFails(getDoc(childRef(other)));
  });
});

describe('deletion (DPDP erasure / Play requirement)', () => {
  it('lets the owning parent delete their own lap', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    await assertSucceeds(deleteDoc(lapRef(db)));
  });

  it('refuses deletion by a different signed-in user', async () => {
    const other = testEnv.authenticatedContext('someone_else').firestore();
    await assertFails(deleteDoc(doc(other, 'laps', LAP_ID)));
    await assertFails(deleteDoc(doc(other, 'pointEvents', `${CHILD}_${DATE}_task_t1`)));
    await assertFails(deleteDoc(doc(other, 'parents', PARENT)));
    await assertFails(deleteDoc(doc(other, 'parents', PARENT, 'children', CHILD)));
  });

  it('still refuses deletion to a signed-out user', async () => {
    const anon = testEnv.unauthenticatedContext().firestore();
    await assertFails(deleteDoc(doc(anon, 'laps', LAP_ID)));
    await assertFails(deleteDoc(doc(anon, 'parents', PARENT)));
  });

  it('never allows updating a ledger line, even for the owner', async () => {
    const db = testEnv.authenticatedContext(PARENT).firestore();
    const ref = doc(db, 'pointEvents', `${CHILD}_${DATE}_task_t1`);
    await assertFails(updateDoc(ref, { xp: 999 }));
  });
});
