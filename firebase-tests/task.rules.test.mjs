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
  serverTimestamp,
  Timestamp,
} from 'firebase/firestore';

// =========================================
// 1. TEST ORTAMI VE SABITLER
// =========================================

const PROJECT_ID = 'demo-fridgemate';

const HOUSE_ID = 'house-001';
const OTHER_HOUSE_ID = 'house-002';

const OWNER_ID = 'owner-001';
const CREATOR_ID = 'creator-001';
const MEMBER_ID = 'member-001';
const OUTSIDER_ID = 'outsider-001';

const TASK_ID = 'task-001';
const UNASSIGNED_TASK_ID = 'task-unassigned';
const COMPLETED_TASK_ID = 'task-completed';

const CREATED_AT = Timestamp.fromDate(
  new Date('2020-01-06T09:00:00Z'),
);

const ASSIGNED_AT = Timestamp.fromDate(
  new Date('2020-01-06T10:00:00Z'),
);

const COMPLETED_AT = Timestamp.fromDate(
  new Date('2020-01-07T12:00:00Z'),
);

const DUE_DATE = Timestamp.fromDate(
  new Date('2030-01-10T18:00:00Z'),
);

let testEnv;

// =========================================
// 2. YARDIMCI FONKSIYONLAR
// =========================================

// Kimligi dogrulanmis kullanici baglantisi.
function userDb(userId) {
  return testEnv
    .authenticatedContext(userId)
    .firestore();
}

// Giris yapmamis kullanici baglantisi.
function anonymousDb() {
  return testEnv
    .unauthenticatedContext()
    .firestore();
}

// Gorev belgesi referansi.
function taskRef(db, taskId = TASK_ID, houseId = HOUSE_ID) {
  return doc(
    db,
    'houses',
    houseId,
    'tasks',
    taskId,
  );
}

// Gorev koleksiyonu referansi.
function tasksRef(db, houseId = HOUSE_ID) {
  return collection(
    db,
    'houses',
    houseId,
    'tasks',
  );
}

// Yeni gorev olusturma verisi.
function newTaskData(createdBy, overrides = {}) {
  return {
    title: 'Bulaşıkları yıka',
    description: 'Mutfaktaki bulaşıkları temizle.',
    weight: 3,
    dueDate: DUE_DATE,

    assignedTo: null,
    assignedAt: null,

    createdBy,
    status: 'pending',

    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),

    completedAt: null,
    completedBy: null,

    ...overrides,
  };
}

// Onceden olusturulmus gorev verisi.
function existingTaskData(overrides = {}) {
  return {
    title: 'Bulaşıkları yıka',
    description: 'Mutfaktaki bulaşıkları temizle.',
    weight: 3,
    dueDate: DUE_DATE,

    assignedTo: MEMBER_ID,
    assignedAt: ASSIGNED_AT,

    createdBy: CREATOR_ID,
    status: 'pending',

    createdAt: CREATED_AT,
    updatedAt: ASSIGNED_AT,

    completedAt: null,
    completedBy: null,

    ...overrides,
  };
}

// Kullanici profili test verisi.
function profileData(
  userId,
  firstName,
  lastName,
  houseId,
) {
  return {
    uid: userId,
    firstName,
    lastName,
    email: `${userId}@example.com`,
    houseId,
    availableDays: [1, 3, 5],
    createdAt: CREATED_AT,
    updatedAt: CREATED_AT,
  };
}

// Ev uyesi test verisi.
function memberData(
  displayName,
  role,
  inviteCode,
) {
  return {
    displayName,
    role,
    availableDays: [1, 3, 5],
    joinedAt: CREATED_AT,
    lastAssignedAt: null,
    joinCode: inviteCode,
  };
}

// =========================================
// 3. TEST VERILERININ HAZIRLANMASI
// =========================================

async function seedTestData() {
  await testEnv.withSecurityRulesDisabled(
    async (context) => {
      const db = context.firestore();
      const batch = writeBatch(db);

      // Kullanici profilleri.
      batch.set(
        doc(db, 'users', OWNER_ID),
        profileData(
          OWNER_ID,
          'Test',
          'Yönetici',
          HOUSE_ID,
        ),
      );

      batch.set(
        doc(db, 'users', CREATOR_ID),
        profileData(
          CREATOR_ID,
          'Test',
          'Oluşturan',
          HOUSE_ID,
        ),
      );

      batch.set(
        doc(db, 'users', MEMBER_ID),
        profileData(
          MEMBER_ID,
          'Test',
          'Üye',
          HOUSE_ID,
        ),
      );

      batch.set(
        doc(db, 'users', OUTSIDER_ID),
        profileData(
          OUTSIDER_ID,
          'Test',
          'Dış Kullanıcı',
          OTHER_HOUSE_ID,
        ),
      );

      // Birinci ev.
      batch.set(
        doc(db, 'houses', HOUSE_ID),
        {
          name: 'Test Evi',
          ownerId: OWNER_ID,
          inviteCode: 'ABCDEFGH23',
          createdAt: CREATED_AT,
          updatedAt: CREATED_AT,
        },
      );

      // Ikinci ev.
      batch.set(
        doc(db, 'houses', OTHER_HOUSE_ID),
        {
          name: 'Diğer Test Evi',
          ownerId: OUTSIDER_ID,
          inviteCode: 'JKLMNPQR45',
          createdAt: CREATED_AT,
          updatedAt: CREATED_AT,
        },
      );

      // Birinci evin uyeleri.
      batch.set(
        doc(
          db,
          'houses',
          HOUSE_ID,
          'members',
          OWNER_ID,
        ),
        memberData(
          'Test Yönetici',
          'owner',
          'ABCDEFGH23',
        ),
      );

      batch.set(
        doc(
          db,
          'houses',
          HOUSE_ID,
          'members',
          CREATOR_ID,
        ),
        memberData(
          'Test Oluşturan',
          'member',
          'ABCDEFGH23',
        ),
      );

      batch.set(
        doc(
          db,
          'houses',
          HOUSE_ID,
          'members',
          MEMBER_ID,
        ),
        memberData(
          'Test Üye',
          'member',
          'ABCDEFGH23',
        ),
      );

      // Ikinci evin uyesi.
      batch.set(
        doc(
          db,
          'houses',
          OTHER_HOUSE_ID,
          'members',
          OUTSIDER_ID,
        ),
        memberData(
          'Test Dış Kullanıcı',
          'owner',
          'JKLMNPQR45',
        ),
      );

      // Davet kodlari.
      batch.set(
        doc(db, 'houseInvites', 'ABCDEFGH23'),
        {
          houseId: HOUSE_ID,
          createdAt: CREATED_AT,
        },
      );

      batch.set(
        doc(db, 'houseInvites', 'JKLMNPQR45'),
        {
          houseId: OTHER_HOUSE_ID,
          createdAt: CREATED_AT,
        },
      );

      // Atanmis ve bekleyen gorev.
      batch.set(
        taskRef(db),
        existingTaskData(),
      );

      // Henuz atanmamis gorev.
      batch.set(
        taskRef(db, UNASSIGNED_TASK_ID),
        existingTaskData({
          title: 'Evi süpür',
          assignedTo: null,
          assignedAt: null,
          updatedAt: CREATED_AT,
        }),
      );

      // Tamamlanmis gorev.
      batch.set(
        taskRef(db, COMPLETED_TASK_ID),
        existingTaskData({
          title: 'Çöpleri çıkar',
          weight: 1,
          status: 'completed',
          completedAt: COMPLETED_AT,
          completedBy: MEMBER_ID,
          updatedAt: COMPLETED_AT,
        }),
      );

      // Baska eve ait gorev.
      batch.set(
        taskRef(
          db,
          TASK_ID,
          OTHER_HOUSE_ID,
        ),
        existingTaskData({
          title: 'Diğer evin görevi',
          createdBy: OUTSIDER_ID,
          assignedTo: null,
          assignedAt: null,
          updatedAt: CREATED_AT,
        }),
      );

      await batch.commit();
    },
  );
}

// =========================================
// 4. TEST ORTAMININ BASLATILMASI
// =========================================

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

// Her testten once temiz bir test ortami olusturulur.
beforeEach(async () => {
  await testEnv.clearFirestore();
  await seedTestData();
});

// Testler bitince baglantilar kapatilir.
after(async () => {
  if (testEnv) {
    await testEnv.cleanup();
  }
});

// =========================================
// 5. GOREV OKUMA VE ERISIM TESTLERI
// =========================================

test('Ev yoneticisi gorev okuyabilir ve listeleyebilir', async () => {
  const db = userDb(OWNER_ID);

  const snapshot = await assertSucceeds(
    getDoc(taskRef(db)),
  );

  assert.equal(snapshot.exists(), true);
  assert.equal(
    snapshot.data().title,
    'Bulaşıkları yıka',
  );

  const tasks = await assertSucceeds(
    getDocs(tasksRef(db)),
  );

  assert.equal(tasks.size, 3);
});

test('Normal ev uyesi gorev okuyabilir ve listeleyebilir', async () => {
  const db = userDb(MEMBER_ID);

  const snapshot = await assertSucceeds(
    getDoc(taskRef(db)),
  );

  assert.equal(snapshot.exists(), true);

  const tasks = await assertSucceeds(
    getDocs(tasksRef(db)),
  );

  assert.equal(tasks.size, 3);
});

test('Baska evin uyesi gorevleri okuyamaz ve listeleyemez', async () => {
  const db = userDb(OUTSIDER_ID);

  await assertFails(
    getDoc(taskRef(db)),
  );

  await assertFails(
    getDocs(tasksRef(db)),
  );

  // Kendi evindeki gorevleri okuyabilmelidir.
  const ownTask = await assertSucceeds(
    getDoc(
      taskRef(
        db,
        TASK_ID,
        OTHER_HOUSE_ID,
      ),
    ),
  );

  assert.equal(ownTask.exists(), true);
});

test('Giris yapmayan kullanici gorev okuyamaz ve listeleyemez', async () => {
  const db = anonymousDb();

  await assertFails(
    getDoc(taskRef(db)),
  );

  await assertFails(
    getDocs(tasksRef(db)),
  );
});

test('Ana koleksiyonda izinsiz gorev olusturulamaz', async () => {
  const db = userDb(OWNER_ID);

  await assertFails(
    setDoc(
      doc(db, 'tasks', 'invalid-root-task'),
      newTaskData(OWNER_ID),
    ),
  );
});

// =========================================
// 6. GOREV OLUSTURMA TESTLERI
// =========================================

test('Ev yoneticisi atanmamis gorev olusturabilir', async () => {
  const db = userDb(OWNER_ID);

  const ref = taskRef(db, 'new-owner-task');

  await assertSucceeds(
    setDoc(ref, newTaskData(OWNER_ID)),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  const data = snapshot.data();

  assert.equal(data.createdBy, OWNER_ID);
  assert.equal(data.status, 'pending');
  assert.equal(data.assignedTo, null);
  assert.equal(data.assignedAt, null);
});

test('Normal ev uyesi atanmamis gorev olusturabilir', async () => {
  const db = userDb(CREATOR_ID);

  const ref = taskRef(db, 'new-member-task');

  await assertSucceeds(
    setDoc(
      ref,
      newTaskData(CREATOR_ID),
    ),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  assert.equal(
    snapshot.data().createdBy,
    CREATOR_ID,
  );
});

test('Gorev olusturulurken ayni evdeki uye atanabilir', async () => {
  const db = userDb(CREATOR_ID);
  const ref = taskRef(db, 'new-assigned-task');

  await assertSucceeds(
    setDoc(
      ref,
      newTaskData(CREATOR_ID, {
        assignedTo: MEMBER_ID,
        assignedAt: serverTimestamp(),
      }),
    ),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  const data = snapshot.data();

  assert.equal(data.assignedTo, MEMBER_ID);
  assert.ok(data.assignedAt instanceof Timestamp);

  assert.equal(
    data.assignedAt.isEqual(data.createdAt),
    true,
  );
});

test('Baska evin uyesi gorev olusturamaz', async () => {
  const db = userDb(OUTSIDER_ID);

  await assertFails(
    setDoc(
      taskRef(db, 'outside-task'),
      newTaskData(OUTSIDER_ID),
    ),
  );
});

test('Giris yapmayan kullanici gorev olusturamaz', async () => {
  const db = anonymousDb();

  await assertFails(
    setDoc(
      taskRef(db, 'anonymous-task'),
      newTaskData(OWNER_ID),
    ),
  );
});

test('Baska kullanici adina gorev olusturulamaz', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    setDoc(
      taskRef(db, 'fake-creator-task'),
      newTaskData(OWNER_ID),
    ),
  );
});

// =========================================
// 7. GECERSIZ GOREV VERISI TESTLERI
// =========================================

const invalidTaskCases = [
  {
    name: 'Bos gorev basligi reddedilir',
    overrides: {
      title: '',
    },
  },
  {
    name: 'Yalnizca bosluktan olusan baslik reddedilir',
    overrides: {
      title: '   ',
    },
  },
  {
    name: '100 karakterden uzun baslik reddedilir',
    overrides: {
      title: 'a'.repeat(101),
    },
  },
  {
    name: '500 karakterden uzun aciklama reddedilir',
    overrides: {
      description: 'a'.repeat(501),
    },
  },
  {
    name: 'Gecersiz aciklama veri tipi reddedilir',
    overrides: {
      description: 123,
    },
  },
  {
    name: 'Sifir gorev agirligi reddedilir',
    overrides: {
      weight: 0,
    },
  },
  {
    name: 'Bes degerinden buyuk agirlik reddedilir',
    overrides: {
      weight: 6,
    },
  },
  {
    name: 'Ondalikli gorev agirligi reddedilir',
    overrides: {
      weight: 2.5,
    },
  },
  {
    name: 'Metin tipindeki gorev agirligi reddedilir',
    overrides: {
      weight: '3',
    },
  },
  {
    name: 'Gecersiz son teslim tarihi reddedilir',
    overrides: {
      dueDate: '2030-01-10',
    },
  },
  {
    name: 'Gecersiz gorev durumu reddedilir',
    overrides: {
      status: 'unknown',
    },
  },
  {
    name: 'Tamamlanmis durumda yeni gorev olusturulamaz',
    overrides: {
      status: 'completed',
      assignedTo: CREATOR_ID,
      assignedAt: serverTimestamp(),
      completedBy: CREATOR_ID,
      completedAt: serverTimestamp(),
    },
  },
  {
    name: 'Sahte olusturulma zamani reddedilir',
    overrides: {
      createdAt: CREATED_AT,
    },
  },
  {
    name: 'Bekleyen gorevde tamamlama bilgisi bulunamaz',
    overrides: {
      completedBy: CREATOR_ID,
      completedAt: serverTimestamp(),
    },
  },
];

for (const invalidCase of invalidTaskCases) {
  test(invalidCase.name, async () => {
    const db = userDb(CREATOR_ID);

    await assertFails(
      setDoc(
        taskRef(db, 'invalid-task'),
        newTaskData(
          CREATOR_ID,
          invalidCase.overrides,
        ),
      ),
    );
  });
}

test('Zorunlu alani eksik gorev olusturulamaz', async () => {
  const db = userDb(CREATOR_ID);
  const data = newTaskData(CREATOR_ID);

  delete data.title;

  await assertFails(
    setDoc(
      taskRef(db, 'missing-field-task'),
      data,
    ),
  );
});

test('Izinsiz ek alan iceren gorev olusturulamaz', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    setDoc(
      taskRef(db, 'extra-field-task'),
      newTaskData(CREATOR_ID, {
        isAdmin: true,
      }),
    ),
  );
});

// =========================================
// 8. GOREV DUZENLEME TESTLERI
// =========================================

test('Gorevi olusturan uye bekleyen gorevi duzenleyebilir', async () => {
  const db = userDb(CREATOR_ID);
  const ref = taskRef(db);

  await assertSucceeds(
    updateDoc(ref, {
      title: 'Mutfağı temizle',
      description: 'Mutfaktaki bütün alanları temizle.',
      weight: 4,
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  assert.equal(
    snapshot.data().title,
    'Mutfağı temizle',
  );

  assert.equal(snapshot.data().weight, 4);
});

test('Ev yoneticisi baska uyenin gorevini duzenleyebilir', async () => {
  const db = userDb(OWNER_ID);
  const ref = taskRef(db);

  await assertSucceeds(
    updateDoc(ref, {
      title: 'Yeni görev başlığı',
      weight: 5,
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  assert.equal(snapshot.data().weight, 5);
  assert.equal(
    snapshot.data().createdBy,
    CREATOR_ID,
  );
});

test('Atanan uye yonetim yetkisi olmadan gorevi duzenleyemez', async () => {
  const db = userDb(MEMBER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      title: 'İzinsiz değişiklik',
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Baska evin uyesi gorev duzenleyemez', async () => {
  const db = userDb(OUTSIDER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      weight: 1,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Gorevi olusturan kullanici kimligi degistirilemez', async () => {
  const db = userDb(OWNER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      createdBy: OWNER_ID,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Gorevin olusturulma zamani degistirilemez', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Sahte guncelleme zamani kullanilamaz', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      title: 'Yeni başlık',
      updatedAt: CREATED_AT,
    }),
  );
});

test('Gecersiz baslik veya agirlik ile gorev duzenlenemez', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      weight: 8,
      updatedAt: serverTimestamp(),
    }),
  );

  await assertFails(
    updateDoc(taskRef(db), {
      title: '',
      updatedAt: serverTimestamp(),
    }),
  );
});

// =========================================
// 9. GOREV ATAMA TESTLERI
// =========================================

test('Atanmamis gorev ayni evdeki uyeye atanabilir', async () => {
  const db = userDb(CREATOR_ID);

  const ref = taskRef(
    db,
    UNASSIGNED_TASK_ID,
  );

  await assertSucceeds(
    updateDoc(ref, {
      assignedTo: MEMBER_ID,
      assignedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  const data = snapshot.data();

  assert.equal(data.assignedTo, MEMBER_ID);
  assert.ok(data.assignedAt instanceof Timestamp);

  assert.equal(
    data.assignedAt.isEqual(data.updatedAt),
    true,
  );
});

test('Ev yoneticisi gorevi yeniden atayabilir', async () => {
  const db = userDb(OWNER_ID);
  const ref = taskRef(db);

  await assertSucceeds(
    updateDoc(ref, {
      assignedTo: OWNER_ID,
      assignedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  assert.equal(
    snapshot.data().assignedTo,
    OWNER_ID,
  );
});

test('Bekleyen gorevin atamasi kaldirilabilir', async () => {
  const db = userDb(CREATOR_ID);
  const ref = taskRef(db);

  await assertSucceeds(
    updateDoc(ref, {
      assignedTo: null,
      assignedAt: null,
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  assert.equal(snapshot.data().assignedTo, null);
  assert.equal(snapshot.data().assignedAt, null);
});

test('Baska evdeki kullaniciya gorev atanamaz', async () => {
  const db = userDb(OWNER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      assignedTo: OUTSIDER_ID,
      assignedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );

  await assertFails(
    setDoc(
      taskRef(db, 'outside-assignment'),
      newTaskData(OWNER_ID, {
        assignedTo: OUTSIDER_ID,
        assignedAt: serverTimestamp(),
      }),
    ),
  );
});

test('Atama tarihi olmadan gorev atanamaz', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    updateDoc(
      taskRef(db, UNASSIGNED_TASK_ID),
      {
        assignedTo: MEMBER_ID,
        assignedAt: null,
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('Atanan uye degismeden atama tarihi degistirilemez', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      assignedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Yeniden atamada sahte atama zamani kullanilamaz', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      assignedTo: OWNER_ID,
      assignedAt: ASSIGNED_AT,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Yetkisiz normal uye gorevi yeniden atayamaz', async () => {
  const db = userDb(MEMBER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      assignedTo: OWNER_ID,
      assignedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );
});

// =========================================
// 10. GOREV TAMAMLAMA TESTLERI
// =========================================

test('Atanan uye kendi gorevini tamamlayabilir', async () => {
  const db = userDb(MEMBER_ID);
  const ref = taskRef(db);

  await assertSucceeds(
    updateDoc(ref, {
      status: 'completed',
      completedBy: MEMBER_ID,
      completedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  const data = snapshot.data();

  assert.equal(data.status, 'completed');
  assert.equal(data.completedBy, MEMBER_ID);

  assert.ok(data.completedAt instanceof Timestamp);

  assert.equal(
    data.completedAt.isEqual(data.updatedAt),
    true,
  );
});

test('Ev yoneticisi baska uyeye atanan gorevi tamamlayamaz', async () => {
  const db = userDb(OWNER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      status: 'completed',
      completedBy: MEMBER_ID,
      completedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Gorevi olusturan uye baskasina atanan gorevi tamamlayamaz', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      status: 'completed',
      completedBy: MEMBER_ID,
      completedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Baska evin uyesi gorevi tamamlayamaz', async () => {
  const db = userDb(OUTSIDER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      status: 'completed',
      completedBy: MEMBER_ID,
      completedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Atanmamis gorev tamamlanamaz', async () => {
  const db = userDb(CREATOR_ID);

  await assertFails(
    updateDoc(
      taskRef(db, UNASSIGNED_TASK_ID),
      {
        status: 'completed',
        completedBy: CREATOR_ID,
        completedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('Gorev tamamlanirken sahte kullanici kimligi kullanilamaz', async () => {
  const db = userDb(MEMBER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      status: 'completed',
      completedBy: OWNER_ID,
      completedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Gorev tamamlanirken sahte zaman kullanilamaz', async () => {
  const db = userDb(MEMBER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      status: 'completed',
      completedBy: MEMBER_ID,
      completedAt: COMPLETED_AT,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Gorev tamamlanirken agirlik izinsiz degistirilemez', async () => {
  const db = userDb(MEMBER_ID);

  await assertFails(
    updateDoc(taskRef(db), {
      status: 'completed',
      completedBy: MEMBER_ID,
      completedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      weight: 5,
    }),
  );
});

// =========================================
// 11. GOREV SILME VE GECMISI KORUMA TESTLERI
// =========================================

test('Gorevi olusturan uye bekleyen gorevi silebilir', async () => {
  const db = userDb(CREATOR_ID);
  const ref = taskRef(db);

  await assertSucceeds(
    deleteDoc(ref),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  assert.equal(snapshot.exists(), false);
});

test('Ev yoneticisi bekleyen gorevi silebilir', async () => {
  const db = userDb(OWNER_ID);
  const ref = taskRef(db);

  await assertSucceeds(
    deleteDoc(ref),
  );

  const snapshot = await assertSucceeds(
    getDoc(ref),
  );

  assert.equal(snapshot.exists(), false);
});

test('Yetkisiz normal uye bekleyen gorevi silemez', async () => {
  const db = userDb(MEMBER_ID);

  await assertFails(
    deleteDoc(taskRef(db)),
  );
});

test('Baska evin uyesi gorev silemez', async () => {
  const db = userDb(OUTSIDER_ID);

  await assertFails(
    deleteDoc(taskRef(db)),
  );
});

test('Tamamlanmis gorev hicbir ev uyesi tarafindan silinemez', async () => {
  for (const userId of [
    OWNER_ID,
    CREATOR_ID,
    MEMBER_ID,
  ]) {
    const db = userDb(userId);

    await assertFails(
      deleteDoc(
        taskRef(db, COMPLETED_TASK_ID),
      ),
    );
  }
});

test('Tamamlanmis gorev duzenlenemez veya yeniden acilamaz', async () => {
  for (const userId of [
    OWNER_ID,
    CREATOR_ID,
    MEMBER_ID,
  ]) {
    const db = userDb(userId);

    const ref = taskRef(
      db,
      COMPLETED_TASK_ID,
    );

    await assertFails(
      updateDoc(ref, {
        weight: 5,
        updatedAt: serverTimestamp(),
      }),
    );

    await assertFails(
      updateDoc(ref, {
        status: 'pending',
        completedBy: null,
        completedAt: null,
        updatedAt: serverTimestamp(),
      }),
    );
  }
});