import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { before, after, beforeEach, test } from 'node:test';

import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from '@firebase/rules-unit-testing';

import {
  doc,
  collection,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
  writeBatch,
  Timestamp,
} from 'firebase/firestore';

const PROJECT_ID = 'demo-fridgemate';

const HOUSE_ID = 'house-001';
const OTHER_HOUSE_ID = 'house-002';

const OWNER_ID = 'owner-001';
const MEMBER_ID = 'member-001';
const SECOND_MEMBER_ID = 'member-002';
const OUTSIDER_ID = 'outsider-001';

const ITEM_ID = 'shopping-001';

const CREATED_AT = Timestamp.fromDate(
  new Date('2020-01-06T09:00:00Z'),
);

let testEnv;

function userDb(userId) {
  return testEnv
    .authenticatedContext(userId)
    .firestore();
}

function anonymousDb() {
  return testEnv
    .unauthenticatedContext()
    .firestore();
}

function itemRef(
  db,
  itemId = ITEM_ID,
  houseId = HOUSE_ID,
) {
  return doc(
    db,
    'houses',
    houseId,
    'shopping',
    itemId,
  );
}

function itemsRef(db, houseId = HOUSE_ID) {
  return collection(
    db,
    'houses',
    houseId,
    'shopping',
  );
}

function itemData(createdBy, overrides = {}) {
  return {
    name: 'Süt',
    quantity: '2 litre',
    purchased: false,
    createdBy,
    ...overrides,
  };
}

function profileData(userId, name, houseId) {
  return {
    uid: userId,
    firstName: name,
    lastName: 'Test',
    email: `${userId}@example.com`,
    houseId,
    availableDays: [1, 3, 5],
    createdAt: CREATED_AT,
    updatedAt: CREATED_AT,
  };
}

function memberData(displayName, role, joinCode) {
  return {
    displayName,
    role,
    availableDays: [1, 3, 5],
    joinedAt: CREATED_AT,
    lastAssignedAt: null,
    joinCode,
  };
}

async function seedTestData() {
  await testEnv.withSecurityRulesDisabled(
    async (context) => {
      const db = context.firestore();
      const batch = writeBatch(db);

      batch.set(doc(db, 'houses', HOUSE_ID), {
        name: 'Test Evi',
        ownerId: OWNER_ID,
        inviteCode: 'ABCDEFGH23',
        createdAt: CREATED_AT,
        updatedAt: CREATED_AT,
      });

      batch.set(doc(db, 'houses', OTHER_HOUSE_ID), {
        name: 'Diğer Test Evi',
        ownerId: OUTSIDER_ID,
        inviteCode: 'JKLMNPQR45',
        createdAt: CREATED_AT,
        updatedAt: CREATED_AT,
      });

      const users = [
        {
          id: OWNER_ID,
          name: 'Yönetici',
          houseId: HOUSE_ID,
          role: 'owner',
          joinCode: 'ABCDEFGH23',
        },
        {
          id: MEMBER_ID,
          name: 'Birinci Üye',
          houseId: HOUSE_ID,
          role: 'member',
          joinCode: 'ABCDEFGH23',
        },
        {
          id: SECOND_MEMBER_ID,
          name: 'İkinci Üye',
          houseId: HOUSE_ID,
          role: 'member',
          joinCode: 'ABCDEFGH23',
        },
        {
          id: OUTSIDER_ID,
          name: 'Dış Kullanıcı',
          houseId: OTHER_HOUSE_ID,
          role: 'owner',
          joinCode: 'JKLMNPQR45',
        },
      ];

      for (const user of users) {
        batch.set(
          doc(db, 'users', user.id),
          profileData(
            user.id,
            user.name,
            user.houseId,
          ),
        );

        batch.set(
          doc(
            db,
            'houses',
            user.houseId,
            'members',
            user.id,
          ),
          memberData(
            user.name,
            user.role,
            user.joinCode,
          ),
        );
      }

      batch.set(
        itemRef(db),
        itemData(MEMBER_ID),
      );

      batch.set(
        itemRef(db, ITEM_ID, OTHER_HOUSE_ID),
        itemData(OUTSIDER_ID, {
          name: 'Ekmek',
          quantity: '1 adet',
        }),
      );

      await batch.commit();
    },
  );
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: readFileSync(
        new URL(
          '../firestore.rules',
          import.meta.url,
        ),
        'utf8',
      ),
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await seedTestData();
});

after(async () => {
  if (testEnv) {
    await testEnv.cleanup();
  }
});

test('Ev yoneticisi ve uyeler listeyi okuyabilir', async () => {
  for (const userId of [
    OWNER_ID,
    MEMBER_ID,
    SECOND_MEMBER_ID,
  ]) {
    const db = userDb(userId);

    const snapshot = await assertSucceeds(
      getDoc(itemRef(db)),
    );

    assert.equal(snapshot.exists(), true);
    assert.equal(snapshot.data().name, 'Süt');

    const items = await assertSucceeds(
      getDocs(itemsRef(db)),
    );

    assert.equal(items.size, 1);
  }
});

test('Ev uyesinin ekledigi urunu diger uyeler gorebilir', async () => {
  const db = userDb(MEMBER_ID);

  await assertSucceeds(
    setDoc(
      itemRef(db, 'new-item'),
      itemData(MEMBER_ID, {
        name: 'Yumurta',
        quantity: '10 adet',
      }),
    ),
  );

  for (const userId of [
    OWNER_ID,
    SECOND_MEMBER_ID,
  ]) {
    const otherDb = userDb(userId);

    const snapshot = await assertSucceeds(
      getDoc(itemRef(otherDb, 'new-item')),
    );

    assert.equal(snapshot.exists(), true);
    assert.equal(snapshot.data().name, 'Yumurta');
    assert.equal(snapshot.data().quantity, '10 adet');
    assert.equal(snapshot.data().createdBy, MEMBER_ID);
    assert.equal(snapshot.data().purchased, false);
  }
});

test('Ev uyesi baska uyenin urununu duzenleyebilir', async () => {
  const db = userDb(SECOND_MEMBER_ID);

  await assertSucceeds(
    updateDoc(itemRef(db), {
      name: 'Laktozsuz süt',
      quantity: '3 litre',
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(itemRef(db)),
  );

  assert.equal(snapshot.data().name, 'Laktozsuz süt');
  assert.equal(snapshot.data().quantity, '3 litre');
  assert.equal(snapshot.data().createdBy, MEMBER_ID);
});

test('Ev uyesi urunu alindi olarak isaretleyebilir', async () => {
  const db = userDb(SECOND_MEMBER_ID);

  await assertSucceeds(
    updateDoc(itemRef(db), {
      purchased: true,
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(itemRef(userDb(MEMBER_ID))),
  );

  assert.equal(snapshot.data().purchased, true);
});

test('Alinan urun tekrar bekleyen duruma getirilebilir', async () => {
  const db = userDb(MEMBER_ID);

  await assertSucceeds(
    updateDoc(itemRef(db), {
      purchased: true,
    }),
  );

  await assertSucceeds(
    updateDoc(itemRef(db), {
      purchased: false,
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(itemRef(db)),
  );

  assert.equal(snapshot.data().purchased, false);
});

test('Ev uyesi baska uyenin urununu silebilir', async () => {
  const db = userDb(SECOND_MEMBER_ID);

  await assertSucceeds(
    deleteDoc(itemRef(db)),
  );

  const snapshot = await assertSucceeds(
    getDoc(itemRef(userDb(MEMBER_ID))),
  );

  assert.equal(snapshot.exists(), false);
});

test('Baska evin uyesi listeye erisemez', async () => {
  const db = userDb(OUTSIDER_ID);

  await assertFails(
    getDoc(itemRef(db)),
  );

  await assertFails(
    getDocs(itemsRef(db)),
  );

  const ownItem = await assertSucceeds(
    getDoc(itemRef(db, ITEM_ID, OTHER_HOUSE_ID)),
  );

  assert.equal(ownItem.data().name, 'Ekmek');
});

test('Baska evin uyesi urun ekleyemez duzenleyemez silemez', async () => {
  const db = userDb(OUTSIDER_ID);

  await assertFails(
    setDoc(
      itemRef(db, 'outside-item'),
      itemData(OUTSIDER_ID),
    ),
  );

  await assertFails(
    updateDoc(itemRef(db), {
      name: 'İzinsiz ürün',
    }),
  );

  await assertFails(
    updateDoc(itemRef(db), {
      purchased: true,
    }),
  );

  await assertFails(
    deleteDoc(itemRef(db)),
  );
});

test('Giris yapmamis kullanici alisveris islemi yapamaz', async () => {
  const db = anonymousDb();

  await assertFails(
    getDoc(itemRef(db)),
  );

  await assertFails(
    getDocs(itemsRef(db)),
  );

  await assertFails(
    setDoc(
      itemRef(db, 'anonymous-item'),
      itemData(MEMBER_ID),
    ),
  );

  await assertFails(
    updateDoc(itemRef(db), {
      purchased: true,
    }),
  );

  await assertFails(
    deleteDoc(itemRef(db)),
  );
});

test('Baska kullanici adina urun olusturulamaz', async () => {
  const db = userDb(MEMBER_ID);

  await assertFails(
    setDoc(
      itemRef(db, 'fake-creator'),
      itemData(OWNER_ID),
    ),
  );
});

test('Urunu ekleyen kullanicinin kimligi degistirilemez', async () => {
  const db = userDb(OWNER_ID);

  await assertFails(
    updateDoc(itemRef(db), {
      createdBy: OWNER_ID,
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(itemRef(db)),
  );

  assert.equal(snapshot.data().createdBy, MEMBER_ID);
});

test('Yeni urun alindi durumunda olusturulamaz', async () => {
  const db = userDb(MEMBER_ID);

  await assertFails(
    setDoc(
      itemRef(db, 'purchased-item'),
      itemData(MEMBER_ID, {
        purchased: true,
      }),
    ),
  );
});

test('Gecersiz urun bilgileri reddedilir', async () => {
  const db = userDb(MEMBER_ID);

  const invalidCases = [
    { name: '' },
    { name: '   ' },
    { name: 'a'.repeat(101) },
    { name: 123 },
    { quantity: '' },
    { quantity: '   ' },
    { quantity: 'a'.repeat(51) },
    { quantity: 2 },
    { purchased: 'true' },
    { createdBy: '' },
    { extraField: true },
  ];

  for (const overrides of invalidCases) {
    await assertFails(
      setDoc(
        itemRef(db, 'invalid-item'),
        itemData(MEMBER_ID, overrides),
      ),
    );
  }
});

test('Zorunlu alani eksik urun olusturulamaz', async () => {
  const db = userDb(MEMBER_ID);

  for (const field of [
    'name',
    'quantity',
    'purchased',
    'createdBy',
  ]) {
    const data = itemData(MEMBER_ID);

    delete data[field];

    await assertFails(
      setDoc(
        itemRef(db, 'missing-field'),
        data,
      ),
    );
  }
});

test('Gecersiz urun guncellemeleri reddedilir', async () => {
  const db = userDb(MEMBER_ID);

  for (const changes of [
    { name: '' },
    { quantity: '   ' },
    { purchased: 1 },
    { extraField: true },
  ]) {
    await assertFails(
      updateDoc(itemRef(db), changes),
    );
  }
});

test('Ana koleksiyona izinsiz urun eklenemez', async () => {
  const db = userDb(MEMBER_ID);

  await assertFails(
    setDoc(
      doc(db, 'shopping', 'root-item'),
      itemData(MEMBER_ID),
    ),
  );
});