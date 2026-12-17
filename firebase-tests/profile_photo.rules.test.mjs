import { before, after, beforeEach, test } from 'node:test';
import { readFileSync } from 'node:fs';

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
  serverTimestamp,
  Timestamp,
  Bytes,
} from 'firebase/firestore';

const PROJECT_ID = 'demo-fridgemate';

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

function userDb(uid) {
  return testEnv.authenticatedContext(uid).firestore();
}

function photoRef(db, uid) {
  return doc(db, 'profilePhotos', uid);
}

function photoBytes(size = 1024) {
  return Bytes.fromUint8Array(new Uint8Array(size));
}

function validPhoto(size = 1024) {
  return {
    photo: photoBytes(size),
    updatedAt: serverTimestamp(),
  };
}

// Her test için başlangıç verilerini hazırlar.
beforeEach(async () => {
  await testEnv.clearFirestore();

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await setDoc(doc(db, 'users', 'user1'), {
      uid: 'user1',
      houseId: 'house1',
    });

    await setDoc(doc(db, 'users', 'user2'), {
      uid: 'user2',
      houseId: 'house1',
    });

    await setDoc(doc(db, 'users', 'user3'), {
      uid: 'user3',
      houseId: 'house2',
    });

    await setDoc(doc(db, 'users', 'user4'), {
      uid: 'user4',
      houseId: null,
    });

    await setDoc(doc(db, 'houses', 'house1'), {
      ownerId: 'user1',
    });

    await setDoc(doc(db, 'houses', 'house2'), {
      ownerId: 'user3',
    });

    await setDoc(
      doc(db, 'houses', 'house1', 'members', 'user1'),
      { role: 'owner' },
    );

    await setDoc(
      doc(db, 'houses', 'house1', 'members', 'user2'),
      { role: 'member' },
    );

    await setDoc(
      doc(db, 'houses', 'house2', 'members', 'user3'),
      { role: 'owner' },
    );

    await setDoc(photoRef(db, 'user1'), {
      photo: photoBytes(),
      updatedAt: Timestamp.now(),
    });
  });
});

test('Kullanıcı kendi fotoğrafını okuyabilir', async () => {
  const db = userDb('user1');

  await assertSucceeds(
    getDoc(photoRef(db, 'user1')),
  );
});

test('Kullanıcı kendi fotoğrafını oluşturabilir', async () => {
  const db = userDb('user2');

  await assertSucceeds(
    setDoc(photoRef(db, 'user2'), validPhoto()),
  );
});

test('Kullanıcı kendi fotoğrafını güncelleyebilir', async () => {
  const db = userDb('user1');

  await assertSucceeds(
    updateDoc(photoRef(db, 'user1'), validPhoto(2048)),
  );
});

test('Kullanıcı kendi fotoğrafını silebilir', async () => {
  const db = userDb('user1');

  await assertSucceeds(
    deleteDoc(photoRef(db, 'user1')),
  );
});

test('Aynı evdeki üye fotoğrafı okuyabilir', async () => {
  const db = userDb('user2');

  await assertSucceeds(
    getDoc(photoRef(db, 'user1')),
  );
});

test('Farklı evdeki kullanıcı fotoğrafı okuyamaz', async () => {
  const db = userDb('user3');

  await assertFails(
    getDoc(photoRef(db, 'user1')),
  );
});

test('Evi olmayan kullanıcı başkasının fotoğrafını okuyamaz', async () => {
  const db = userDb('user4');

  await assertFails(
    getDoc(photoRef(db, 'user1')),
  );
});

test('Evi olmayan kullanıcı kendi fotoğrafını ekleyebilir', async () => {
  const db = userDb('user4');

  await assertSucceeds(
    setDoc(photoRef(db, 'user4'), validPhoto()),
  );
});

test('Başkasının adına fotoğraf oluşturulamaz', async () => {
  const db = userDb('user1');

  await assertFails(
    setDoc(photoRef(db, 'user2'), validPhoto()),
  );
});

test('Başkasının fotoğrafı değiştirilemez', async () => {
  const db = userDb('user2');

  await assertFails(
    updateDoc(photoRef(db, 'user1'), validPhoto(2048)),
  );
});

test('Başkasının fotoğrafı silinemez', async () => {
  const db = userDb('user2');

  await assertFails(
    deleteDoc(photoRef(db, 'user1')),
  );
});

test('Oturum açmadan fotoğraf okunamaz', async () => {
  const db = testEnv.unauthenticatedContext().firestore();

  await assertFails(
    getDoc(photoRef(db, 'user1')),
  );
});

test('Oturum açmadan fotoğraf eklenemez', async () => {
  const db = testEnv.unauthenticatedContext().firestore();

  await assertFails(
    setDoc(photoRef(db, 'user2'), validPhoto()),
  );
});

test('Tüm profil fotoğrafları listelenemez', async () => {
  const db = userDb('user1');

  await assertFails(
    getDocs(collection(db, 'profilePhotos')),
  );
});

test('Tam 50 KiB fotoğraf kabul edilir', async () => {
  const db = userDb('user2');

  await assertSucceeds(
    setDoc(photoRef(db, 'user2'), validPhoto(51200)),
  );
});

test('50 KiB sınırını aşan fotoğraf reddedilir', async () => {
  const db = userDb('user2');

  await assertFails(
    setDoc(photoRef(db, 'user2'), validPhoto(51201)),
  );
});

test('Boş fotoğraf verisi reddedilir', async () => {
  const db = userDb('user2');

  await assertFails(
    setDoc(photoRef(db, 'user2'), validPhoto(0)),
  );
});

test('Metin biçimindeki fotoğraf verisi reddedilir', async () => {
  const db = userDb('user2');

  await assertFails(
    setDoc(photoRef(db, 'user2'), {
      photo: 'gecersiz-veri',
      updatedAt: serverTimestamp(),
    }),
  );
});

test('İzin verilmeyen ek alanlar reddedilir', async () => {
  const db = userDb('user2');

  await assertFails(
    setDoc(photoRef(db, 'user2'), {
      ...validPhoto(),
      extraField: 'gecersiz',
    }),
  );
});

test('Güncelleme zamanı olmayan belge reddedilir', async () => {
  const db = userDb('user2');

  await assertFails(
    setDoc(photoRef(db, 'user2'), {
      photo: photoBytes(),
    }),
  );
});

test('Geçersiz güncelleme zamanı reddedilir', async () => {
  const db = userDb('user2');

  await assertFails(
    setDoc(photoRef(db, 'user2'), {
      photo: photoBytes(),
      updatedAt: Timestamp.fromMillis(0),
    }),
  );
});

test('Üyelik kaydı silinen kullanıcı fotoğrafı okuyamaz', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await deleteDoc(
      doc(db, 'houses', 'house1', 'members', 'user2'),
    );
  });

  const db = userDb('user2');

  await assertFails(
    getDoc(photoRef(db, 'user1')),
  );
});

test('Fotoğraf sahibinin üyeliği yoksa erişim reddedilir', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await deleteDoc(
      doc(db, 'houses', 'house1', 'members', 'user1'),
    );
  });

  const db = userDb('user2');

  await assertFails(
    getDoc(photoRef(db, 'user1')),
  );
});