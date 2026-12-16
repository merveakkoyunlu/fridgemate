import { readFileSync } from 'node:fs';
import { before, after, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';

import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from '@firebase/rules-unit-testing';

import {
  doc,
  setDoc,
  getDoc,
  updateDoc,
  deleteDoc,
  serverTimestamp,
  Timestamp,
} from 'firebase/firestore';

const projectId = 'demo-fridgemate';
const houseId = 'house001';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: readFileSync(
        new URL('../firestore.rules', import.meta.url),
        'utf8',
      ),
    },
  });
});

after(async () => {
  if (env) {
    await env.cleanup();
  }
});

beforeEach(async () => {
  await env.clearFirestore();

  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await setDoc(
      doc(db, 'houses', houseId),
      {
        name: 'Test Evi',
        ownerId: 'userA',
      },
    );

    for (const uid of ['userA', 'userB', 'userC']) {
      await setDoc(
        doc(db, 'houses', houseId, 'members', uid),
        {
          displayName: uid,
          role: uid === 'userA' ? 'owner' : 'member',
        },
      );
    }
  });
});

function userDb(uid) {
  return env.authenticatedContext(uid).firestore();
}

function budgetRef(db, id = '2026-12') {
  return doc(
    db,
    'houses',
    houseId,
    'budgets',
    id,
  );
}

function budgetData(overrides = {}) {
  return {
    year: 2026,
    month: 12,
    amountKurus: 500000,
    updatedBy: 'userA',
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function createBudget(
  db,
  overrides = {},
  id = '2026-12',
) {
  return setDoc(
    budgetRef(db, id),
    budgetData(overrides),
  );
}

test('Ev yoneticisi butce olusturabilir', async () => {
  const db = userDb('userA');

  await assertSucceeds(createBudget(db));

  const snapshot = await assertSucceeds(
    getDoc(budgetRef(db)),
  );

  assert.equal(snapshot.data().amountKurus, 500000);
  assert.equal(snapshot.data().year, 2026);
  assert.equal(snapshot.data().month, 12);
});

test('Ev uyeleri butceyi okuyabilir', async () => {
  await assertSucceeds(
    createBudget(userDb('userA')),
  );

  await assertSucceeds(
    getDoc(budgetRef(userDb('userB'))),
  );
});

test('Ev disindaki kullanici butceyi okuyamaz', async () => {
  await assertSucceeds(
    createBudget(userDb('userA')),
  );

  await assertFails(
    getDoc(budgetRef(userDb('outsider'))),
  );
});

test('Giris yapmayan kullanici butceyi okuyamaz', async () => {
  await assertSucceeds(
    createBudget(userDb('userA')),
  );

  const db = env.unauthenticatedContext().firestore();

  await assertFails(
    getDoc(budgetRef(db)),
  );
});

test('Normal ev uyesi butce olusturamaz', async () => {
  await assertFails(
    createBudget(userDb('userB'), {
      updatedBy: 'userB',
    }),
  );
});

test('Ev disindaki kullanici butce olusturamaz', async () => {
  await assertFails(
    createBudget(userDb('outsider'), {
      updatedBy: 'outsider',
    }),
  );
});

test('Ev yoneticisi butceyi guncelleyebilir', async () => {
  const db = userDb('userA');

  await assertSucceeds(createBudget(db));

  await assertSucceeds(
    updateDoc(budgetRef(db), {
      amountKurus: 750000,
      updatedBy: 'userA',
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(budgetRef(db)),
  );

  assert.equal(snapshot.data().amountKurus, 750000);
});

test('Normal ev uyesi butceyi guncelleyemez', async () => {
  await assertSucceeds(
    createBudget(userDb('userA')),
  );

  await assertFails(
    updateDoc(budgetRef(userDb('userB')), {
      amountKurus: 900000,
      updatedBy: 'userB',
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Ev yoneticisi butceyi silebilir', async () => {
  const db = userDb('userA');

  await assertSucceeds(createBudget(db));

  await assertSucceeds(
    deleteDoc(budgetRef(db)),
  );

  const snapshot = await assertSucceeds(
    getDoc(budgetRef(db)),
  );

  assert.equal(snapshot.exists(), false);
});

test('Normal ev uyesi butceyi silemez', async () => {
  await assertSucceeds(
    createBudget(userDb('userA')),
  );

  await assertFails(
    deleteDoc(budgetRef(userDb('userB'))),
  );
});

test('Gecersiz butce tutarlari reddedilir', async () => {
  const db = userDb('userA');

  for (const amount of [
    0,
    -1000,
    12.5,
    1000000001,
  ]) {
    await assertFails(
      createBudget(db, {
        amountKurus: amount,
      }),
    );
  }
});

test('Gecersiz ay ve yil reddedilir', async () => {
  const db = userDb('userA');

  for (const month of [0, 13, 1.5, '12']) {
    await assertFails(
      createBudget(db, { month }),
    );
  }

  for (const year of [0, 10000, 2026.5, '2026']) {
    await assertFails(
      createBudget(db, { year }),
    );
  }
});

test('Belge kimligi butce donemiyle eslesmelidir', async () => {
  const db = userDb('userA');

  await assertFails(
    createBudget(db, {}, '2026-11'),
  );

  await assertFails(
    createBudget(db, {}, 'invalid'),
  );
});

test('Tek haneli aylar sifirla tamamlanir', async () => {
  const db = userDb('userA');

  await assertSucceeds(
    createBudget(
      db,
      {
        year: 2027,
        month: 1,
      },
      '2027-01',
    ),
  );

  await assertFails(
    createBudget(
      db,
      {
        year: 2027,
        month: 1,
      },
      '2027-1',
    ),
  );
});

test('Farkli aylara ayri butce kaydedilebilir', async () => {
  const db = userDb('userA');

  await assertSucceeds(createBudget(db));

  await assertSucceeds(
    createBudget(
      db,
      {
        year: 2027,
        month: 1,
        amountKurus: 800000,
      },
      '2027-01',
    ),
  );

  const first = await assertSucceeds(
    getDoc(budgetRef(db, '2026-12')),
  );

  const second = await assertSucceeds(
    getDoc(budgetRef(db, '2027-01')),
  );

  assert.equal(first.data().amountKurus, 500000);
  assert.equal(second.data().amountKurus, 800000);
});

test('Mevcut butcenin donemi degistirilemez', async () => {
  const db = userDb('userA');

  await assertSucceeds(createBudget(db));

  await assertFails(
    updateDoc(budgetRef(db), {
      month: 11,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Guncelleyen kullanici taklit edilemez', async () => {
  const db = userDb('userA');

  await assertFails(
    createBudget(db, {
      updatedBy: 'userB',
    }),
  );
});

test('Sunucu zamani disinda guncelleme tarihi reddedilir', async () => {
  const db = userDb('userA');

  await assertFails(
    createBudget(db, {
      updatedAt: Timestamp.fromDate(
        new Date('2020-01-01T00:00:00Z'),
      ),
    }),
  );
});

test('Tanimlanmayan ek alanlar reddedilir', async () => {
  const db = userDb('userA');

  await assertFails(
    createBudget(db, {
      unexpectedField: true,
    }),
  );
});

test('Maksimum gecerli butce kabul edilir', async () => {
  const db = userDb('userA');

  await assertSucceeds(
    createBudget(db, {
      amountKurus: 1000000000,
    }),
  );
});