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
  writeBatch,
  serverTimestamp,
} from 'firebase/firestore';

// ==================================================
// 1. TEST ORTAMI
// ==================================================

const PROJECT_ID = 'demo-fridgemate';

const OWNER = 'owner001';
const MEMBER = 'member001';
const OUTSIDER = 'outsider001';

const HOUSE_ID = 'house001';
const SECOND_HOUSE_ID = 'house002';

const INVITE_CODE = 'K7MP9X4R2W';
const SECOND_INVITE_CODE = 'ABCD234567';
const INVALID_INVITE_CODE = 'ZZZZZZZZZZ';

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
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
  if (testEnv) {
    await testEnv.cleanup();
  }
});

// Her testten once sadece yerel demo verileri temizlenir.
beforeEach(async () => {
  await testEnv.clearFirestore();

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await Promise.all([
      setDoc(doc(db, 'users', OWNER), {
        uid: OWNER,
        firstName: 'Ev',
        lastName: 'Yoneticisi',
        email: 'owner@example.com',
        availableDays: [1, 3, 5],
      }),

      setDoc(doc(db, 'users', MEMBER), {
        uid: MEMBER,
        firstName: 'Normal',
        lastName: 'Uye',
        email: 'member@example.com',
        availableDays: [2, 4, 6],
      }),

      setDoc(doc(db, 'users', OUTSIDER), {
        uid: OUTSIDER,
        firstName: 'Disaridaki',
        lastName: 'Kullanici',
        email: 'outsider@example.com',
        availableDays: [],
      }),
    ]);
  });
});

// ==================================================
// 2. YARDIMCI FONKSIYONLAR
// ==================================================

function userDb(uid) {
  return testEnv.authenticatedContext(uid).firestore();
}

function anonymousDb() {
  return testEnv.unauthenticatedContext().firestore();
}

function houseData(uid, code) {
  return {
    name: 'Bizim Ev',
    ownerId: uid,
    inviteCode: code,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

function memberData(
  displayName,
  role,
  days,
  code,
) {
  return {
    displayName,
    role,
    availableDays: days,
    joinedAt: serverTimestamp(),
    lastAssignedAt: null,
    joinCode: code,
  };
}

// HouseService tarafindaki dort atomik yazmayi temsil eder.
function createHouse(
  db,
  uid = OWNER,
  houseId = HOUSE_ID,
  code = INVITE_CODE,
  displayName = 'Ev Yoneticisi',
  days = [1, 3, 5],
) {
  const batch = writeBatch(db);

  batch.set(
    doc(db, 'houses', houseId),
    houseData(uid, code),
  );

  batch.set(
    doc(db, 'houses', houseId, 'members', uid),
    memberData(displayName, 'owner', days, code),
  );

  batch.set(
    doc(db, 'houseInvites', code),
    {
      houseId,
      createdAt: serverTimestamp(),
    },
  );

  batch.update(
    doc(db, 'users', uid),
    {
      houseId,
      updatedAt: serverTimestamp(),
    },
  );

  return batch.commit();
}

// Eve katilma isleminin iki atomik yazmasi.
function joinHouse(
  db,
  uid = MEMBER,
  houseId = HOUSE_ID,
  code = INVITE_CODE,
  role = 'member',
  displayName = 'Normal Uye',
  days = [2, 4, 6],
) {
  const batch = writeBatch(db);

  batch.set(
    doc(db, 'houses', houseId, 'members', uid),
    memberData(displayName, role, days, code),
  );

  batch.update(
    doc(db, 'users', uid),
    {
      houseId,
      updatedAt: serverTimestamp(),
    },
  );

  return batch.commit();
}

async function prepareHouse() {
  await assertSucceeds(
    createHouse(userDb(OWNER)),
  );
}

async function prepareHouseWithMember() {
  await prepareHouse();

  await assertSucceeds(
    joinHouse(userDb(MEMBER)),
  );
}

function updateAvailability(db, uid, days) {
  const batch = writeBatch(db);

  batch.update(
    doc(db, 'houses', HOUSE_ID, 'members', uid),
    {
      availableDays: days,
    },
  );

  batch.update(
    doc(db, 'users', uid),
    {
      availableDays: days,
      updatedAt: serverTimestamp(),
    },
  );

  return batch.commit();
}

const preferences = {
  cleanliness: 'balanced',
  sleepNoise: 'flexible',
  guests: 'sometimes',
  smoking: 'noSmoking',
  sharedShopping: 'shared',
};

const searchPreferences = {
  cityCode: 25,
  district: 'Yakutiye',
  minBudget: 3000,
  maxBudget: 10000,
  housingStatus: 'lookingForHome',
};

async function createRoommateProfile(uid, displayName) {
  const db = userDb(uid);
  const batch = writeBatch(db);

  batch.update(
    doc(db, 'users', uid),
    {
      preferences,
      searchPreferences,
      updatedAt: serverTimestamp(),
    },
  );

  batch.set(
    doc(db, 'roommateProfiles', uid),
    {
      uid,
      displayName,
      preferences,
      searchPreferences,
      updatedAt: serverTimestamp(),
    },
  );

  await assertSucceeds(batch.commit());
}

// ==================================================
// 3. KULLANICI PROFILI GUVENLIK TESTLERI
// ==================================================

// TEST 1
test('Kullanici yalnizca kendi profilini okuyabilir', async () => {
  const db = userDb(OWNER);

  await assertSucceeds(
    getDoc(doc(db, 'users', OWNER)),
  );

  await assertFails(
    getDoc(doc(db, 'users', MEMBER)),
  );
});

// TEST 2
test('Yeni profil izinsiz houseId ile olusturulamaz', async () => {
  const db = userDb('newUser');

  await assertFails(
    setDoc(doc(db, 'users', 'newUser'), {
      uid: 'newUser',
      firstName: 'Yeni',
      lastName: 'Kullanici',
      houseId: HOUSE_ID,
    }),
  );
});

// TEST 3
test('Normal profil guncellemesi calismaya devam eder', async () => {
  await prepareHouse();

  const db = userDb(OWNER);

  const userRef = doc(db, 'users', OWNER);

  const memberRef = doc(
    db,
    'houses',
    HOUSE_ID,
    'members',
    OWNER,
  );

  const currentProfile = await getDoc(userRef);

  const lastName = currentProfile.data().lastName;

  const newFirstName = 'Yeni Ad';

  const newDisplayName =
    newFirstName + ' ' + lastName.trim();

  const batch = writeBatch(db);

  batch.update(userRef, {
    firstName: newFirstName,
    updatedAt: serverTimestamp(),
  });

  batch.update(memberRef, {
    displayName: newDisplayName,
  });

  await assertSucceeds(batch.commit());

  const profile = await getDoc(userRef);
  const member = await getDoc(memberRef);

  assert.equal(profile.data().houseId, HOUSE_ID);

  assert.equal(
    profile.data().firstName,
    newFirstName,
  );

  assert.equal(
    member.data().displayName,
    newDisplayName,
  );
});

// ==================================================
// 4. EV OLUSTURMA TESTLERI
// ==================================================

// TEST 4
test('Ev ve ilgili dort belge birlikte olusturulabilir', async () => {
  await prepareHouse();

  const db = userDb(OWNER);

  const house = await assertSucceeds(
    getDoc(doc(db, 'houses', HOUSE_ID)),
  );

  const member = await assertSucceeds(
    getDoc(
      doc(db, 'houses', HOUSE_ID, 'members', OWNER),
    ),
  );

  const invite = await assertSucceeds(
    getDoc(doc(db, 'houseInvites', INVITE_CODE)),
  );

  const user = await assertSucceeds(
    getDoc(doc(db, 'users', OWNER)),
  );

  assert.equal(house.data().ownerId, OWNER);
  assert.equal(house.data().inviteCode, INVITE_CODE);
  assert.equal(member.data().role, 'owner');
  assert.equal(invite.data().houseId, HOUSE_ID);
  assert.equal(user.data().houseId, HOUSE_ID);
});

// TEST 5
test('Eksik kayitlarla ev olusturulamaz', async () => {
  const db = userDb(OWNER);

  await assertFails(
    setDoc(
      doc(db, 'houses', HOUSE_ID),
      houseData(OWNER, INVITE_CODE),
    ),
  );
});

// TEST 6
test('Kullanici houseId alanini dogrudan degistiremez', async () => {
  const db = userDb(OWNER);

  await assertFails(
    updateDoc(doc(db, 'users', OWNER), {
      houseId: HOUSE_ID,
      updatedAt: serverTimestamp(),
    }),
  );
});

// TEST 7
test('Giris yapmayan kullanici ev okuyamaz veya olusturamaz', async () => {
  await prepareHouse();

  const db = anonymousDb();

  await assertFails(
    getDoc(doc(db, 'houses', HOUSE_ID)),
  );

  await assertFails(
    setDoc(
      doc(db, 'houses', SECOND_HOUSE_ID),
      houseData(OUTSIDER, SECOND_INVITE_CODE),
    ),
  );

  await assertFails(
    getDoc(doc(db, 'houseInvites', INVITE_CODE)),
  );
});

// ==================================================
// 5. DAVET KODU VE EVE KATILMA TESTLERI
// ==================================================

// TEST 8
test('Tek davet kodu sorgulanabilir ancak kodlar listelenemez', async () => {
  await prepareHouse();

  const db = userDb(MEMBER);

  const invite = await assertSucceeds(
    getDoc(doc(db, 'houseInvites', INVITE_CODE)),
  );

  assert.equal(invite.data().houseId, HOUSE_ID);

  const missingInvite = await assertSucceeds(
    getDoc(doc(db, 'houseInvites', INVALID_INVITE_CODE)),
  );

  assert.equal(missingInvite.exists(), false);

  await assertFails(
    getDocs(collection(db, 'houseInvites')),
  );
});

// TEST 9
test('Gecerli davet koduyla eve katilinabilir', async () => {
  await prepareHouseWithMember();

  const db = userDb(MEMBER);

  const member = await assertSucceeds(
    getDoc(
      doc(db, 'houses', HOUSE_ID, 'members', MEMBER),
    ),
  );

  const user = await getDoc(
    doc(db, 'users', MEMBER),
  );

  assert.equal(member.data().role, 'member');
  assert.equal(user.data().houseId, HOUSE_ID);
});

// TEST 10
test('Gecersiz davet koduyla eve katilinamaz', async () => {
  await prepareHouse();

  await assertFails(
    joinHouse(
      userDb(MEMBER),
      MEMBER,
      HOUSE_ID,
      INVALID_INVITE_CODE,
    ),
  );
});

// TEST 11
test('Kullanici ayni anda ikinci bir eve katilamaz', async () => {
  await prepareHouseWithMember();

  await assertSucceeds(
    createHouse(
      userDb(OUTSIDER),
      OUTSIDER,
      SECOND_HOUSE_ID,
      SECOND_INVITE_CODE,
      'Disaridaki Kullanici',
      [],
    ),
  );

  await assertFails(
    joinHouse(
      userDb(MEMBER),
      MEMBER,
      SECOND_HOUSE_ID,
      SECOND_INVITE_CODE,
    ),
  );
});

// TEST 12
test('Normal uye kendisini yonetici yapamaz', async () => {
  await prepareHouseWithMember();

  const db = userDb(MEMBER);

  await assertFails(
    updateDoc(
      doc(db, 'houses', HOUSE_ID, 'members', MEMBER),
      { role: 'owner' },
    ),
  );
});

// TEST 13
test('Eve katilirken izinsiz yonetici rolu alinamaz', async () => {
  await prepareHouse();

  await assertFails(
    joinHouse(
      userDb(MEMBER),
      MEMBER,
      HOUSE_ID,
      INVITE_CODE,
      'owner',
    ),
  );
});

// ==================================================
// 6. EV VE UYELIK OKUMA TESTLERI
// ==================================================

// TEST 14
test('Ev uyesi olmayan kisi ev bilgilerini okuyamaz', async () => {
  await prepareHouse();

  const db = userDb(OUTSIDER);

  await assertFails(
    getDoc(doc(db, 'houses', HOUSE_ID)),
  );

  await assertFails(
    getDocs(
      collection(db, 'houses', HOUSE_ID, 'members'),
    ),
  );
});

// TEST 15
test('Ev uyeleri ev bilgilerini ve uyeleri okuyabilir', async () => {
  await prepareHouseWithMember();

  const db = userDb(MEMBER);

  await assertSucceeds(
    getDoc(doc(db, 'houses', HOUSE_ID)),
  );

  const members = await assertSucceeds(
    getDocs(
      collection(db, 'houses', HOUSE_ID, 'members'),
    ),
  );

  assert.equal(members.size, 2);

  await assertFails(
    getDocs(collection(db, 'houses')),
  );
});

// ==================================================
// 7. EV GUNCELLEME TESTLERI
// ==================================================

// TEST 16
test('Ev yoneticisi ev adini guncelleyebilir', async () => {
  await prepareHouse();

  const db = userDb(OWNER);

  await assertSucceeds(
    updateDoc(doc(db, 'houses', HOUSE_ID), {
      name: 'Yeni Evimiz',
      updatedAt: serverTimestamp(),
    }),
  );

  const house = await getDoc(
    doc(db, 'houses', HOUSE_ID),
  );

  assert.equal(house.data().name, 'Yeni Evimiz');
});

// TEST 17
test('Normal uye ev adini degistiremez', async () => {
  await prepareHouseWithMember();

  const db = userDb(MEMBER);

  await assertFails(
    updateDoc(doc(db, 'houses', HOUSE_ID), {
      name: 'Izinsiz Ad',
      updatedAt: serverTimestamp(),
    }),
  );
});

// TEST 18
test('Ev yoneticisi ownerId alanini dogrudan degistiremez', async () => {
  await prepareHouseWithMember();

  const db = userDb(OWNER);

  await assertFails(
    updateDoc(doc(db, 'houses', HOUSE_ID), {
      ownerId: MEMBER,
      updatedAt: serverTimestamp(),
    }),
  );
});

// ==================================================
// 8. MUSAITLIK TESTLERI
// ==================================================

// TEST 19
test('Uye kendi musaitlik bilgilerini guncelleyebilir', async () => {
  await prepareHouseWithMember();

  const db = userDb(MEMBER);

  await assertSucceeds(
    updateAvailability(db, MEMBER, [1, 3, 7]),
  );

  const profile = await getDoc(
    doc(db, 'users', MEMBER),
  );

  const member = await getDoc(
    doc(db, 'houses', HOUSE_ID, 'members', MEMBER),
  );

  assert.deepEqual(
    profile.data().availableDays,
    [1, 3, 7],
  );

  assert.deepEqual(
    member.data().availableDays,
    [1, 3, 7],
  );
});

// TEST 20
test('Baska bir uyenin musaitlik bilgisi degistirilemez', async () => {
  await prepareHouseWithMember();

  const db = userDb(MEMBER);

  await assertFails(
    updateDoc(
      doc(db, 'houses', HOUSE_ID, 'members', OWNER),
      {
        availableDays: [7],
      },
    ),
  );
});

// TEST 21
test('Gecersiz musaitlik gunleri reddedilir', async () => {
  await prepareHouseWithMember();

  const db = userDb(MEMBER);

  await assertFails(
    updateAvailability(db, MEMBER, [0, 8]),
  );

  await assertFails(
    updateAvailability(db, MEMBER, [1, 1, 3]),
  );
});

// ==================================================
// 9. DAVET KODU KORUMASI
// ==================================================

// TEST 22
test('Mevcut davet kodu baska bir eve aktarilamaz', async () => {
  await prepareHouse();

  const db = userDb(MEMBER);

  await assertFails(
    updateDoc(doc(db, 'houseInvites', INVITE_CODE), {
      houseId: SECOND_HOUSE_ID,
    }),
  );
});

// ==================================================
// 10. MEVCUT MODULLERIN REGRESYON TESTLERI
// ==================================================

// TEST 23
test('Ev arkadasi eslestirme profilleri calismaya devam eder', async () => {
  await prepareHouse();

  await createRoommateProfile(
    OWNER,
    'Ev Yoneticisi',
  );

  const db = userDb(MEMBER);

  const profile = await assertSucceeds(
    getDoc(doc(db, 'roommateProfiles', OWNER)),
  );

  assert.equal(profile.data().uid, OWNER);

  assert.deepEqual(
    profile.data().preferences,
    preferences,
  );
  assert.deepEqual(
    profile.data().searchPreferences,
    searchPreferences,
  );

  await assertFails(
    updateDoc(doc(db, 'roommateProfiles', OWNER), {
      displayName: 'Izinsiz Ad',
      updatedAt: serverTimestamp(),
    }),
  );
});

// TEST 24
test('Tanisma istegi olusturma ve kabul etme korunur', async () => {
  await createRoommateProfile(
    OWNER,
    'Ev Yoneticisi',
  );

  await createRoommateProfile(
    MEMBER,
    'Normal Uye',
  );

  const senderDb = userDb(OWNER);
  const receiverDb = userDb(MEMBER);
  const outsiderDb = userDb(OUTSIDER);

  const requestId = `${OWNER}_${MEMBER}`;

  await assertSucceeds(
    setDoc(
      doc(senderDb, 'roommateRequests', requestId),
      {
        senderId: OWNER,
        senderName: 'Ev Yoneticisi',
        receiverId: MEMBER,
        receiverName: 'Normal Uye',
        status: 'pending',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      },
    ),
  );

  await assertFails(
    getDoc(
      doc(outsiderDb, 'roommateRequests', requestId),
    ),
  );

  await assertFails(
    updateDoc(
      doc(senderDb, 'roommateRequests', requestId),
      {
        status: 'accepted',
        updatedAt: serverTimestamp(),
      },
    ),
  );

  await assertSucceeds(
    updateDoc(
      doc(receiverDb, 'roommateRequests', requestId),
      {
        status: 'accepted',
        updatedAt: serverTimestamp(),
      },
    ),
  );

  const request = await getDoc(
    doc(receiverDb, 'roommateRequests', requestId),
  );

  assert.equal(request.data().status, 'accepted');
});

// ==================================================
// 11. EK VERI TUTARLILIGI VE GUVENLIK TESTLERI
// ==================================================

// TEST 25
test('Profil ve uyelik musaitlik bilgileri tutarsiz yapilamaz', async () => {
  await prepareHouseWithMember();

  const db = userDb(MEMBER);

  await assertFails(
    updateDoc(doc(db, 'users', MEMBER), {
      availableDays: [7],
      updatedAt: serverTimestamp(),
    }),
  );
});

// TEST 26
test('Eve katilirken sahte gorunen ad kullanilamaz', async () => {
  await prepareHouse();

  await assertFails(
    joinHouse(
      userDb(MEMBER),
      MEMBER,
      HOUSE_ID,
      INVITE_CODE,
      'member',
      'Sahte Kullanici Adi',
    ),
  );
});