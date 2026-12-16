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
  writeBatch,
  serverTimestamp,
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

function settlementRef(db, id = 'payment001') {
  return doc(
    db,
    'houses',
    houseId,
    'settlements',
    id,
  );
}

function lockRef(db) {
  return doc(
    db,
    'houses',
    houseId,
    'settlementLocks',
    'userA',
    'recipients',
    'userB',
  );
}

function paymentData(overrides = {}) {
  return {
    fromUserId: 'userA',
    toUserId: 'userB',
    amountKurus: 50000,
    status: 'pending',
    createdAt: serverTimestamp(),
    resolvedAt: null,
    ...overrides,
  };
}

function reportPayment(
  db,
  id = 'payment001',
  overrides = {},
) {
  const batch = writeBatch(db);

  batch.set(
    settlementRef(db, id),
    paymentData(overrides),
  );

  batch.set(lockRef(db), {
    settlementId: id,
  });

  return batch.commit();
}

function resolvePayment(
  db,
  status = 'approved',
  overrides = {},
) {
  const batch = writeBatch(db);

  batch.update(
    settlementRef(db),
    {
      status,
      resolvedAt: serverTimestamp(),
      ...overrides,
    },
  );

  batch.delete(lockRef(db));

  return batch.commit();
}

test('Gecerli odeme ve kilit birlikte olusturulur', async () => {
  const db = userDb('userA');

  await assertSucceeds(reportPayment(db));

  const payment = await assertSucceeds(
    getDoc(settlementRef(db)),
  );

  const lock = await assertSucceeds(
    getDoc(lockRef(db)),
  );

  assert.equal(payment.data().status, 'pending');
  assert.equal(payment.data().amountKurus, 50000);
  assert.equal(lock.data().settlementId, 'payment001');
});

test('Ev uyesi odeme kaydini okuyabilir', async () => {
  await assertSucceeds(
    reportPayment(userDb('userA')),
  );

  await assertSucceeds(
    getDoc(settlementRef(userDb('userC'))),
  );
});

test('Ev disindaki kullanici odemeyi okuyamaz', async () => {
  await assertSucceeds(
    reportPayment(userDb('userA')),
  );

  await assertFails(
    getDoc(settlementRef(userDb('outsider'))),
  );
});

test('Giris yapmayan kullanici odemeyi okuyamaz', async () => {
  await assertSucceeds(
    reportPayment(userDb('userA')),
  );

  const db = env.unauthenticatedContext().firestore();

  await assertFails(
    getDoc(settlementRef(db)),
  );
});

test('Baska kullanici adina odeme bildirilemez', async () => {
  await assertFails(
    reportPayment(userDb('userC')),
  );
});

test('Sifir veya negatif tutar kabul edilmez', async () => {
  const db = userDb('userA');

  await assertFails(
    reportPayment(db, 'payment001', {
      amountKurus: 0,
    }),
  );

  await assertFails(
    reportPayment(db, 'payment002', {
      amountKurus: -500,
    }),
  );
});

test('Kilit olmadan odeme olusturulamaz', async () => {
  const db = userDb('userA');

  await assertFails(
    setDoc(settlementRef(db), paymentData()),
  );
});

test('Odeme olmadan kilit olusturulamaz', async () => {
  const db = userDb('userA');

  await assertFails(
    setDoc(lockRef(db), {
      settlementId: 'payment001',
    }),
  );
});

test('Ikinci bekleyen odeme engellenir', async () => {
  const db = userDb('userA');

  await assertSucceeds(reportPayment(db));

  await assertFails(
    reportPayment(db, 'payment002'),
  );
});

test('Alici odemeyi onaylayabilir', async () => {
  await assertSucceeds(
    reportPayment(userDb('userA')),
  );

  const receiver = userDb('userB');

  await assertSucceeds(
    resolvePayment(receiver, 'approved'),
  );

  const payment = await assertSucceeds(
    getDoc(settlementRef(receiver)),
  );

  const lock = await assertSucceeds(
    getDoc(lockRef(receiver)),
  );

  assert.equal(payment.data().status, 'approved');
  assert.equal(lock.exists(), false);
});

test('Alici odemeyi reddedebilir', async () => {
  await assertSucceeds(
    reportPayment(userDb('userA')),
  );

  const receiver = userDb('userB');

  await assertSucceeds(
    resolvePayment(receiver, 'rejected'),
  );

  const payment = await assertSucceeds(
    getDoc(settlementRef(receiver)),
  );

  assert.equal(payment.data().status, 'rejected');
});

test('Gonderen kendi odemesini onaylayamaz', async () => {
  const sender = userDb('userA');

  await assertSucceeds(reportPayment(sender));

  await assertFails(
    resolvePayment(sender, 'approved'),
  );
});

test('Odeme tutari onay sirasinda degistirilemez', async () => {
  await assertSucceeds(
    reportPayment(userDb('userA')),
  );

  await assertFails(
    resolvePayment(userDb('userB'), 'approved', {
      amountKurus: 90000,
    }),
  );
});

test('Kilit kaldirilmadan odeme onaylanamaz', async () => {
  await assertSucceeds(
    reportPayment(userDb('userA')),
  );

  const receiver = userDb('userB');

  await assertFails(
    updateDoc(settlementRef(receiver), {
      status: 'approved',
      resolvedAt: serverTimestamp(),
    }),
  );
});

test('Kilit bagimsiz olarak silinemez', async () => {
  await assertSucceeds(
    reportPayment(userDb('userA')),
  );

  await assertFails(
    deleteDoc(lockRef(userDb('userB'))),
  );
});

test('Odeme gecmisi silinemez', async () => {
  const sender = userDb('userA');

  await assertSucceeds(reportPayment(sender));

  await assertFails(
    deleteDoc(settlementRef(sender)),
  );
});

test('Onaylanan odeme yeniden reddedilemez', async () => {
  await assertSucceeds(
    reportPayment(userDb('userA')),
  );

  const receiver = userDb('userB');

  await assertSucceeds(
    resolvePayment(receiver, 'approved'),
  );

  await assertFails(
    updateDoc(settlementRef(receiver), {
      status: 'rejected',
      resolvedAt: serverTimestamp(),
    }),
  );
});

test('Sonuclanan odemeden sonra yeni talep olusturulabilir', async () => {
  const sender = userDb('userA');
  const receiver = userDb('userB');

  await assertSucceeds(reportPayment(sender));

  await assertSucceeds(
    resolvePayment(receiver, 'approved'),
  );

  await assertSucceeds(
    reportPayment(sender, 'payment002'),
  );
});