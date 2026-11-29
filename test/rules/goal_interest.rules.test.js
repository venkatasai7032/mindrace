/**
 * Rules tests for the V2 `goalInterests` block — the "tell me when this is ready"
 * counter.
 *
 * Run with the rest:  cd test/rules && npm install && npm test
 * NOT run in the sandbox that wrote them (no Java/emulator).
 */
const fs = require('fs');
const path = require('path');
const { initializeTestEnvironment, assertFails, assertSucceeds } =
  require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, deleteDoc } =
  require('firebase/firestore');

const rules = fs.readFileSync(
  path.join(__dirname, '..', '..', 'firestore.rules'),
  'utf8',
);

const UID = 'parent_1';
const OTHER = 'parent_2';
const GOAL = 'group2';
const id = `${UID}_${GOAL}`;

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

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

const record = (overrides = {}) => ({
  parentUid: UID,
  goalId: GOAL,
  createdAt: new Date(),
  ...overrides,
});

describe('goalInterests/{id}', function () {
  beforeEach(async function () {
    await env.clearFirestore();
  });

  it('a parent can register interest in a goal they cannot open yet', async function () {
    await assertSucceeds(setDoc(doc(as(UID), 'goalInterests', id), record()));
  });

  it('signed-out users cannot register', async function () {
    await assertFails(setDoc(doc(anon(), 'goalInterests', id), record()));
  });

  it('cannot register on behalf of another parent', async function () {
    await assertFails(
      setDoc(doc(as(OTHER), 'goalInterests', id), record({ parentUid: UID })),
    );
  });

  it('the doc id must be derived from the caller and the goal', async function () {
    // Otherwise one parent could create a document under a different goal id and
    // the count would not match the goal it counts.
    await assertFails(
      setDoc(doc(as(UID), 'goalInterests', UID + '_police'), record()),
    );
  });

  it('a second tap is REFUSED rather than inflating the count', async function () {
    await assertSucceeds(setDoc(doc(as(UID), 'goalInterests', id), record()));
    await assertFails(setDoc(doc(as(UID), 'goalInterests', id), record()));
    await assertFails(
      updateDoc(doc(as(UID), 'goalInterests', id), { goalId: 'police_constable' }),
    );
  });

  it('an interest record cannot be deleted (it is a fact, not a preference)', async function () {
    await assertSucceeds(setDoc(doc(as(UID), 'goalInterests', id), record()));
    await assertFails(deleteDoc(doc(as(UID), 'goalInterests', id)));
  });

  it('stores nothing personal — extra fields are refused', async function () {
    await assertFails(
      setDoc(
        doc(as(UID), 'goalInterests', id),
        record({ childName: 'Asha', phone: '9999999999' }),
      ),
    );
  });

  it('a client cannot back-date createdAt', async function () {
    await assertFails(
      setDoc(
        doc(as(UID), 'goalInterests', id),
        record({ createdAt: new Date(2020, 0, 1) }),
      ),
    );
  });

  it("another parent cannot read this parent's record", async function () {
    await assertSucceeds(setDoc(doc(as(UID), 'goalInterests', id), record()));
    await assertFails(getDoc(doc(as(OTHER), 'goalInterests', id)));
  });

  it('the owner can read their own record', async function () {
    await assertSucceeds(setDoc(doc(as(UID), 'goalInterests', id), record()));
    await assertSucceeds(getDoc(doc(as(UID), 'goalInterests', id)));
  });
});
