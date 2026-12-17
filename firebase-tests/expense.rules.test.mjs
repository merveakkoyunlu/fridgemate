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

const dueDate = Timestamp.fromDate(
  new Date('2026-12-20T00:00:00Z'),
);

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

function expenseRef(db, id = 'expense001') {
  return doc(db, 'houses', houseId, 'expenses', id);
}

function billRef(db, id = 'bill001') {
  return doc(db, 'houses', houseId, 'upcomingBills', id);
}

function expenseData(overrides = {}) {
  return {
    title: 'Market alisverisi',
    category: 'groceries',
    billType: null,
    amountKurus: 60000,
    paidBy: 'userB',
    participantIds: ['userA', 'userB'],
    expenseDate: Timestamp.fromDate(
      new Date('2026-12-01T00:00:00Z'),
    ),
    dueDate: null,
    createdBy: 'userB',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function billData(overrides = {}) {
  return {
    title: 'Elektrik faturasi',
    billType: 'electricity',
    amountKurus: 75000,
    participantIds: ['userA', 'userB'],
    dueDate,
    createdBy: 'userB',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function createExpense(db, overrides = {}) {
  return setDoc(
    expenseRef(db),
    expenseData(overrides),
  );
}

function createBill(db, overrides = {}) {
  return setDoc(
    billRef(db),
    billData(overrides),
  );
}

function paidBillData(uid = 'userC', overrides = {}) {
  return expenseData({
    title: 'Elektrik faturasi',
    category: 'bill',
    billType: 'electricity',
    amountKurus: 75000,
    paidBy: uid,
    participantIds: ['userA', 'userB'],
    createdBy: uid,
    dueDate,
    ...overrides,
  });
}

function payBill(db, uid = 'userC', overrides = {}) {
  const batch = writeBatch(db);

  batch.set(
    expenseRef(db, 'bill_bill001'),
    paidBillData(uid, overrides),
  );

  batch.delete(billRef(db));

  return batch.commit();
}

test('Ev uyesi gecerli harcama olusturabilir', async () => {
  const db = userDb('userB');

  await assertSucceeds(createExpense(db));

  const snapshot = await assertSucceeds(
    getDoc(expenseRef(db)),
  );

  assert.equal(snapshot.data().amountKurus, 60000);
});

test('Ev uyeleri harcamalari okuyabilir', async () => {
  await assertSucceeds(
    createExpense(userDb('userB')),
  );

  await assertSucceeds(
    getDoc(expenseRef(userDb('userC'))),
  );
});

test('Ev disindaki kullanici gider okuyamaz', async () => {
  await assertSucceeds(
    createExpense(userDb('userB')),
  );

  await assertFails(
    getDoc(expenseRef(userDb('outsider'))),
  );
});

test('Ev disindaki kullanici gider olusturamaz', async () => {
  await assertFails(
    createExpense(userDb('outsider'), {
      createdBy: 'outsider',
    }),
  );
});

test('Baskasi adina gider kaydi olusturulamaz', async () => {
  await assertFails(
    createExpense(userDb('userC')),
  );
});

test('Gecersiz gider tutarlari reddedilir', async () => {
  const db = userDb('userB');

  for (const amount of [0, -100, 1.5, 100000001]) {
    await assertFails(
      createExpense(db, {
        amountKurus: amount,
      }),
    );
  }
});

test('Ev disindaki kisi odeyen olarak secilemez', async () => {
  await assertFails(
    createExpense(userDb('userB'), {
      paidBy: 'outsider',
    }),
  );
});

test('Ev disindaki kisi katilimci olamaz', async () => {
  await assertFails(
    createExpense(userDb('userB'), {
      participantIds: ['userA', 'outsider'],
    }),
  );
});

test('Tekrarlanan ve bos katilimcilar reddedilir', async () => {
  const db = userDb('userB');

  await assertFails(
    createExpense(db, {
      participantIds: ['userA', 'userA'],
    }),
  );

  await assertFails(
    createExpense(db, {
      participantIds: [],
    }),
  );
});

test('Sekiz katilimcili gider olusturulabilir', async () => {
  await assertSucceeds(
    createExpense(userDb('userB'), {
      paidBy: 'userA',
      participantIds: memberIds.filter(
        (uid) => uid !== 'userB',
      ),
    }),
  );
});

test('Gider sahibi harcamayi duzenleyebilir', async () => {
  const db = userDb('userB');

  await assertSucceeds(createExpense(db));

  await assertSucceeds(
    updateDoc(expenseRef(db), {
      title: 'Haftalik market alisverisi',
      amountKurus: 65000,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Ev yoneticisi gideri duzenleyebilir', async () => {
  await assertSucceeds(
    createExpense(userDb('userB')),
  );

  await assertSucceeds(
    updateDoc(expenseRef(userDb('userA')), {
      amountKurus: 70000,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Diger uye gideri duzenleyemez ve silemez', async () => {
  await assertSucceeds(
    createExpense(userDb('userB')),
  );

  const db = userDb('userC');

  await assertFails(
    updateDoc(expenseRef(db), {
      amountKurus: 70000,
      updatedAt: serverTimestamp(),
    }),
  );

  await assertFails(
    deleteDoc(expenseRef(db)),
  );
});

test('Giderin olusturan kullanicisi degistirilemez', async () => {
  const db = userDb('userB');

  await assertSucceeds(createExpense(db));

  await assertFails(
    updateDoc(expenseRef(db), {
      createdBy: 'userA',
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Gider sahibi kendi giderini silebilir', async () => {
  const db = userDb('userB');

  await assertSucceeds(createExpense(db));

  await assertSucceeds(
    deleteDoc(expenseRef(db)),
  );
});

test('Gecersiz gider kategorisi reddedilir', async () => {
  await assertFails(
    createExpense(userDb('userB'), {
      category: 'invalid',
    }),
  );
});

test('Fatura disindaki giderlerde fatura turu olamaz', async () => {
  await assertFails(
    createExpense(userDb('userB'), {
      billType: 'electricity',
    }),
  );
});

test('Gelecekteki harcama tarihi reddedilir', async () => {
  await assertFails(
    createExpense(userDb('userB'), {
      expenseDate: Timestamp.fromDate(
        new Date('2099-01-01T00:00:00Z'),
      ),
    }),
  );
});

test('Gecerli bekleyen fatura olusturulabilir', async () => {
  const db = userDb('userB');

  await assertSucceeds(createBill(db));

  const snapshot = await assertSucceeds(
    getDoc(billRef(db)),
  );

  assert.equal(snapshot.data().amountKurus, 75000);
});

test('Ev disindaki kullanici faturayi okuyamaz', async () => {
  await assertSucceeds(
    createBill(userDb('userB')),
  );

  await assertFails(
    getDoc(billRef(userDb('outsider'))),
  );
});

test('Gecersiz fatura turu reddedilir', async () => {
  await assertFails(
    createBill(userDb('userB'), {
      billType: 'unknown',
    }),
  );
});

test('Fatura sahibi faturayi duzenleyebilir', async () => {
  const db = userDb('userB');

  await assertSucceeds(createBill(db));

  await assertSucceeds(
    updateDoc(billRef(db), {
      amountKurus: 80000,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Fatura sahibi faturayi silebilir', async () => {
  const db = userDb('userB');

  await assertSucceeds(createBill(db));

  await assertSucceeds(
    deleteDoc(billRef(db)),
  );
});

test('Diger uye faturayi bagimsiz olarak silemez', async () => {
  await assertSucceeds(
    createBill(userDb('userB')),
  );

  await assertFails(
    deleteDoc(billRef(userDb('userC'))),
  );
});

test('Fatura odemesi atomik olarak gidere donusturulur', async () => {
  await assertSucceeds(
    createBill(userDb('userB')),
  );

  const db = userDb('userC');

  await assertSucceeds(payBill(db));

  const pending = await assertSucceeds(
    getDoc(billRef(db)),
  );

  const expense = await assertSucceeds(
    getDoc(expenseRef(db, 'bill_bill001')),
  );

  assert.equal(pending.exists(), false);
  assert.equal(expense.exists(), true);
  assert.equal(expense.data().paidBy, 'userC');
  assert.equal(expense.data().amountKurus, 75000);
});

test('Sekiz katilimcili fatura odemesi basarili olur', async () => {
  const participants = memberIds.filter(
    (uid) => uid !== 'userC',
  );

  await assertSucceeds(
    createBill(userDb('userB'), {
      participantIds: participants,
    }),
  );

  await assertSucceeds(
    payBill(userDb('userC'), 'userC', {
      participantIds: participants,
    }),
  );
});

test('Fatura tutari odeme sirasinda degistirilemez', async () => {
  await assertSucceeds(
    createBill(userDb('userB')),
  );

  await assertFails(
    payBill(userDb('userC'), 'userC', {
      amountKurus: 100000,
    }),
  );
});

test('Fatura katilimcilari odeme sirasinda degistirilemez', async () => {
  await assertSucceeds(
    createBill(userDb('userB')),
  );

  await assertFails(
    payBill(userDb('userC'), 'userC', {
      participantIds: ['userA'],
    }),
  );
});

test('Baska kullanici adina fatura odemesi yapilamaz', async () => {
  await assertSucceeds(
    createBill(userDb('userB')),
  );

  await assertFails(
    payBill(userDb('userC'), 'userC', {
      paidBy: 'userB',
    }),
  );
});

test('Bekleyen fatura silinmeden gider olusturulamaz', async () => {
  await assertSucceeds(
    createBill(userDb('userB')),
  );

  const db = userDb('userC');

  await assertFails(
    setDoc(
      expenseRef(db, 'bill_bill001'),
      paidBillData(),
    ),
  );
});

test('Mevcut olmayan faturadan gider olusturulamaz', async () => {
  const db = userDb('userC');

  await assertFails(
    setDoc(
      expenseRef(db, 'bill_bill001'),
      paidBillData(),
    ),
  );
});

test('Ayni bekleyen fatura ikinci kez odenemez', async () => {
  await assertSucceeds(
    createBill(userDb('userB')),
  );

  const db = userDb('userC');

  await assertSucceeds(payBill(db));

  await assertFails(payBill(db));
});

test('Tekrarlanan fatura kimligi bagimsiz olusturulamaz', async () => {
  const db = userDb('userB');

  await assertFails(
    setDoc(
      billRef(db, 'rec_template001_2026-12'),
      billData(),
    ),
  );
});test('Market gideri son odeme tarihi ile olusturulabilir', async () => {
     const db = userDb('userB');

     await assertSucceeds(
       createExpense(db, {
         dueDate,
       }),
     );

     const snapshot = await assertSucceeds(
       getDoc(expenseRef(db)),
     );

     assert.equal(
       snapshot.data().dueDate.toMillis(),
       dueDate.toMillis(),
     );
   });

   test('Gider son odeme tarihi olmadan olusturulabilir', async () => {
     const db = userDb('userB');

     await assertSucceeds(
       createExpense(db, {
         dueDate: null,
       }),
     );
   });

   test('Gecersiz son odeme tarihi reddedilir', async () => {
     const db = userDb('userB');

     for (const invalidDate of [
       '2026-12-24',
       123456,
       true,
       {},
       [],
     ]) {
       await assertFails(
         createExpense(db, {
           dueDate: invalidDate,
         }),
       );
     }
   });

   test('Gider sahibi son odeme tarihi ekleyebilir', async () => {
     const db = userDb('userB');

     await assertSucceeds(createExpense(db));

     await assertSucceeds(
       updateDoc(expenseRef(db), {
         dueDate,
         updatedAt: serverTimestamp(),
       }),
     );
   });

   test('Gider sahibi son odeme tarihini kaldirabilir', async () => {
     const db = userDb('userB');

     await assertSucceeds(
       createExpense(db, {
         dueDate,
       }),
     );

     await assertSucceeds(
       updateDoc(expenseRef(db), {
         dueDate: null,
         updatedAt: serverTimestamp(),
       }),
     );
   });

   test('Yetkisiz uye son odeme tarihini degistiremez', async () => {
     await assertSucceeds(
       createExpense(userDb('userB')),
     );

     await assertFails(
       updateDoc(expenseRef(userDb('userC')), {
         dueDate,
         updatedAt: serverTimestamp(),
       }),
     );
   });

   test('Ev disindaki kullanici tarihli gider olusturamaz', async () => {
     await assertFails(
       createExpense(userDb('outsider'), {
         createdBy: 'outsider',
         dueDate,
       }),
     );
   });

   test('Son odeme tarihi eklenirken harcama tarihi korunur', async () => {
     const db = userDb('userB');

     await assertSucceeds(createExpense(db));

     const before = await assertSucceeds(
       getDoc(expenseRef(db)),
     );

     await assertSucceeds(
       updateDoc(expenseRef(db), {
         dueDate,
         updatedAt: serverTimestamp(),
       }),
     );

     const after = await assertSucceeds(
       getDoc(expenseRef(db)),
     );

     assert.equal(
       before.data().expenseDate.toMillis(),
       after.data().expenseDate.toMillis(),
     );
   });