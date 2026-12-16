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
  Timestamp,
} from 'firebase/firestore';

const projectId = 'demo-fridgemate';
const houseId = 'house001';
const templateId = 'template001';

const now = new Date();

const year = now.getUTCFullYear();
const month = now.getUTCMonth() + 1;

const period =
  `${year}-${String(month).padStart(2, '0')}`;

const occurrenceId =
  `rec_${templateId}_${period}`;

const memberIds = [
  'userA',
  'userB',
  'userC',
  'userD',
  'userE',
  'userF',
  'userG',
  'userH',
  'userI',
];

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

    for (const uid of memberIds) {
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

function templateRef(db) {
  return doc(
    db,
    'houses',
    houseId,
    'recurringBills',
    templateId,
  );
}

function billRef(db, id = occurrenceId) {
  return doc(
    db,
    'houses',
    houseId,
    'upcomingBills',
    id,
  );
}

function occurrenceRef(db, id = occurrenceId) {
  return doc(
    db,
    'houses',
    houseId,
    'recurringBillOccurrences',
    id,
  );
}

function expenseRef(db) {
  return doc(
    db,
    'houses',
    houseId,
    'expenses',
    `bill_${occurrenceId}`,
  );
}

function dueDate(day = 15) {
  const lastDay = new Date(
    Date.UTC(year, month, 0),
  ).getUTCDate();

  return Timestamp.fromDate(
    new Date(
      Date.UTC(
        year,
        month - 1,
        Math.min(day, lastDay),
      ),
    ),
  );
}

function templateData(overrides = {}) {
  return {
    title: 'Internet faturasi',
    billType: 'internet',
    amountKurus: 80000,
    participantIds: ['userA', 'userB'],
    dueDay: 15,
    startYear: year,
    startMonth: month,
    isActive: true,
    createdBy: 'userB',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function billData(uid = 'userC', overrides = {}) {
  return {
    title: 'Internet faturasi',
    billType: 'internet',
    amountKurus: 80000,
    participantIds: ['userA', 'userB'],
    dueDate: dueDate(),
    createdBy: uid,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function occurrenceData(uid = 'userC', overrides = {}) {
  return {
    templateId,
    billId: occurrenceId,
    year,
    month,
    createdBy: uid,
    createdAt: serverTimestamp(),
    ...overrides,
  };
}

function createTemplate(overrides = {}) {
  return setDoc(
    templateRef(userDb('userB')),
    templateData(overrides),
  );
}

function generateBill(
  db,
  uid = 'userC',
  billOverrides = {},
  occurrenceOverrides = {},
) {
  const batch = writeBatch(db);

  batch.set(
    billRef(db),
    billData(uid, billOverrides),
  );

  batch.set(
    occurrenceRef(db),
    occurrenceData(uid, occurrenceOverrides),
  );

  return batch.commit();
}

test('Ev uyesi gecerli sablon olusturabilir', async () => {
  await assertSucceeds(createTemplate());

  const snapshot = await assertSucceeds(
    getDoc(templateRef(userDb('userB'))),
  );

  assert.equal(snapshot.data().amountKurus, 80000);
  assert.equal(snapshot.data().isActive, true);
});

test('Ev uyeleri sablonlari okuyabilir', async () => {
  await assertSucceeds(createTemplate());

  await assertSucceeds(
    getDoc(templateRef(userDb('userC'))),
  );
});

test('Ev disindaki kullanici sablon okuyamaz', async () => {
  await assertSucceeds(createTemplate());

  await assertFails(
    getDoc(templateRef(userDb('outsider'))),
  );
});

test('Ev disindaki kullanici sablon olusturamaz', async () => {
  const db = userDb('outsider');

  await assertFails(
    setDoc(
      templateRef(db),
      templateData({ createdBy: 'outsider' }),
    ),
  );
});

test('Gecersiz odeme gunu reddedilir', async () => {
  await assertFails(createTemplate({ dueDay: 0 }));
  await assertFails(createTemplate({ dueDay: 32 }));
});

test('Gecersiz tutar reddedilir', async () => {
  await assertFails(createTemplate({ amountKurus: 0 }));
  await assertFails(createTemplate({ amountKurus: -500 }));
  await assertFails(createTemplate({ amountKurus: 100000001 }));
});

test('Gecersiz katilimcilar reddedilir', async () => {
  await assertFails(
    createTemplate({
      participantIds: ['userA', 'outsider'],
    }),
  );

  await assertFails(
    createTemplate({
      participantIds: ['userA', 'userA'],
    }),
  );
});

test('Sablon sahibi sablonu duzenleyebilir', async () => {
  await assertSucceeds(createTemplate());

  await assertSucceeds(
    updateDoc(templateRef(userDb('userB')), {
      amountKurus: 90000,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Ev yoneticisi sablonu duzenleyebilir', async () => {
  await assertSucceeds(createTemplate());

  await assertSucceeds(
    updateDoc(templateRef(userDb('userA')), {
      dueDay: 20,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Diger uye sablonu duzenleyemez ve silemez', async () => {
  await assertSucceeds(createTemplate());

  const db = userDb('userC');

  await assertFails(
    updateDoc(templateRef(db), {
      amountKurus: 90000,
      updatedAt: serverTimestamp(),
    }),
  );

  await assertFails(deleteDoc(templateRef(db)));
});

test('Sablon sahibi sablonu duraklatabilir', async () => {
  await assertSucceeds(createTemplate());

  await assertSucceeds(
    updateDoc(templateRef(userDb('userB')), {
      isActive: false,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Gecerli aylik fatura ve donem kaydi olusturulur', async () => {
  await assertSucceeds(createTemplate());

  const db = userDb('userC');

  await assertSucceeds(generateBill(db));

  const bill = await assertSucceeds(getDoc(billRef(db)));
  const occurrence = await assertSucceeds(
    getDoc(occurrenceRef(db)),
  );

  assert.equal(bill.exists(), true);
  assert.equal(occurrence.exists(), true);
  assert.equal(bill.data().amountKurus, 80000);
  assert.equal(occurrence.data().billId, occurrenceId);
});

test('Sekiz katilimcili fatura uretilebilir', async () => {
  const participants = memberIds.filter(
    (uid) => uid !== 'userC',
  );

  await assertSucceeds(
    createTemplate({
      participantIds: participants,
    }),
  );

  await assertSucceeds(
    generateBill(userDb('userC'), 'userC', {
      participantIds: participants,
    }),
  );
});

test('Pasif sablondan fatura olusturulamaz', async () => {
  await assertSucceeds(createTemplate());

  await assertSucceeds(
    updateDoc(templateRef(userDb('userB')), {
      isActive: false,
      updatedAt: serverTimestamp(),
    }),
  );

  await assertFails(generateBill(userDb('userC')));
});

test('Gelecekte baslayacak sablon kullanilamaz', async () => {
  await assertSucceeds(
    createTemplate({
      startYear: year + 1,
    }),
  );

  await assertFails(generateBill(userDb('userC')));
});

test('Mevcut olmayan sablondan fatura olusturulamaz', async () => {
  await assertFails(generateBill(userDb('userC')));
});

test('Sablon tutari uretim sirasinda degistirilemez', async () => {
  await assertSucceeds(createTemplate());

  await assertFails(
    generateBill(userDb('userC'), 'userC', {
      amountKurus: 99999,
    }),
  );
});

test('Sablon katilimcilari degistirilemez', async () => {
  await assertSucceeds(createTemplate());

  await assertFails(
    generateBill(userDb('userC'), 'userC', {
      participantIds: ['userA'],
    }),
  );
});

test('Son odeme tarihi sablonla eslesmelidir', async () => {
  await assertSucceeds(createTemplate());

  await assertFails(
    generateBill(userDb('userC'), 'userC', {
      dueDate: dueDate(20),
    }),
  );
});

test('Ay sonu odeme gunu dogru hesaplanir', async () => {
  await assertSucceeds(createTemplate({ dueDay: 31 }));

  await assertSucceeds(
    generateBill(userDb('userC'), 'userC', {
      dueDate: dueDate(31),
    }),
  );
});

test('Donem kaydi olmadan fatura olusturulamaz', async () => {
  await assertSucceeds(createTemplate());

  const db = userDb('userC');

  await assertFails(
    setDoc(billRef(db), billData()),
  );
});

test('Fatura olmadan donem kaydi olusturulamaz', async () => {
  await assertSucceeds(createTemplate());

  const db = userDb('userC');

  await assertFails(
    setDoc(occurrenceRef(db), occurrenceData()),
  );
});

test('Gecersiz donem kimligi reddedilir', async () => {
  await assertSucceeds(createTemplate());

  await assertFails(
    generateBill(userDb('userC'), 'userC', {}, {
      billId: 'invalid-id',
    }),
  );
});

test('Ayni donemde ikinci fatura olusturulamaz', async () => {
  await assertSucceeds(createTemplate());

  const db = userDb('userC');

  await assertSucceeds(generateBill(db));
  await assertFails(generateBill(db));
});

test('Donem kaydi guncellenemez', async () => {
  await assertSucceeds(createTemplate());

  const db = userDb('userC');

  await assertSucceeds(generateBill(db));

  await assertFails(
    updateDoc(occurrenceRef(db), {
      month: month === 12 ? 11 : 12,
    }),
  );
});

test('Donem kaydini ev yoneticisi bile silemez', async () => {
  await assertSucceeds(createTemplate());
  await assertSucceeds(generateBill(userDb('userC')));

  await assertFails(
    deleteDoc(occurrenceRef(userDb('userA'))),
  );
});

test('Fatura silinse bile ayni donemde yeniden uretilmez', async () => {
  await assertSucceeds(createTemplate());

  const db = userDb('userC');

  await assertSucceeds(generateBill(db));
  await assertSucceeds(deleteDoc(billRef(db)));

  await assertFails(generateBill(db));

  await assertFails(
    setDoc(billRef(db), billData()),
  );

  const occurrence = await assertSucceeds(
    getDoc(occurrenceRef(db)),
  );

  assert.equal(occurrence.exists(), true);
});

test('Odenen fatura yeniden olusturulamaz', async () => {
  await assertSucceeds(createTemplate());

  const db = userDb('userC');

  await assertSucceeds(generateBill(db));

  const batch = writeBatch(db);

  batch.set(expenseRef(db), {
    title: 'Internet faturasi',
    category: 'bill',
    billType: 'internet',
    amountKurus: 80000,
    participantIds: ['userA', 'userB'],
    paidBy: 'userC',
    createdBy: 'userC',
    expenseDate: Timestamp.fromMillis(
      Date.now() - 86400000,
    ),
    dueDate: dueDate(),
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  });

  batch.delete(billRef(db));

  await assertSucceeds(batch.commit());

  await assertFails(generateBill(db));

  const expense = await assertSucceeds(
    getDoc(expenseRef(db)),
  );

  const occurrence = await assertSucceeds(
    getDoc(occurrenceRef(db)),
  );

  assert.equal(expense.exists(), true);
  assert.equal(occurrence.exists(), true);
});

test('Es zamanli uretimde yalnizca bir kayit olusur', async () => {
  await assertSucceeds(createTemplate());

  const results = await Promise.allSettled([
    generateBill(userDb('userC'), 'userC'),
    generateBill(userDb('userA'), 'userA'),
  ]);

  assert.equal(
    results.filter(
      (result) => result.status === 'fulfilled',
    ).length,
    1,
  );

  assert.equal(
    results.filter(
      (result) => result.status === 'rejected',
    ).length,
    1,
  );
});

test('Sablon silinse bile donem kaydi korunur', async () => {
  await assertSucceeds(createTemplate());

  const db = userDb('userC');

  await assertSucceeds(generateBill(db));

  await assertSucceeds(
    deleteDoc(templateRef(userDb('userB'))),
  );

  const occurrence = await assertSucceeds(
    getDoc(occurrenceRef(db)),
  );

  assert.equal(occurrence.exists(), true);
});