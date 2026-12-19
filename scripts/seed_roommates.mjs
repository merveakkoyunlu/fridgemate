
const PROJECT_ID = 'fridgemate-a0ad7';
const TOTAL_USERS = 100;
const PREFIX = 'fridgemate_demo_v1_';

// Rastgele kullanıcı isimleri
const names = [
  'Zeynep', 'Elif', 'Merve', 'Ayşe',
  'İrem', 'Ece', 'Deniz', 'Selin',
  'Büşra', 'Melis', 'İlayda', 'Ceren',
  'Duru', 'Sude', 'Aslı', 'Sena',
  'Ahmet', 'Mehmet', 'Emre', 'Can',
  'Burak', 'Kerem', 'Mert', 'Eren',
  'Berk', 'Arda', 'Ali', 'Onur',
  'Yusuf', 'Umut'
];

// Şehir ve ilçe dağılımları
const locations = [
  {
    cityCode: 42,
    count: 40,
    districts: [
      'Selçuklu',
      'Meram',
      'Karatay'
    ]
  },
  {
    cityCode: 35,
    count: 20,
    districts: [
      'Bornova',
      'Buca',
      'Konak',
      'Karşıyaka'
    ]
  },
  {
    cityCode: 34,
    count: 20,
    districts: [
      'Kadıköy',
      'Üsküdar',
      'Beşiktaş',
      'Maltepe'
    ]
  },
  {
    cityCode: 6,
    count: 10,
    districts: [
      'Çankaya',
      'Keçiören',
      'Yenimahalle'
    ]
  },
  {
    cityCode: 25,
    count: 10,
    districts: [
      'Yakutiye',
      'Palandöken',
      'Aziziye'
    ]
  }
];

// Diziden rastgele eleman seçer.
function randomChoice(array) {
  return array[
    Math.floor(Math.random() * array.length)
  ];
}

// Belirtilen aralıkta rastgele tam sayı üretir.
function randomInt(min, max) {
  return Math.floor(
    Math.random() * (max - min + 1)
  ) + min;
}

// Yaşam tarzı tercihlerini oluşturur.
function generateLifestylePreferences() {
  return {
    cleanliness: randomChoice([
      'relaxed',
      'balanced',
      'strict'
    ]),

    sleepNoise: randomChoice([
      'earlyQuiet',
      'lateActive',
      'flexible'
    ]),

    guests: randomChoice([
      'rarely',
      'sometimes',
      'often'
    ]),

    smoking: randomChoice([
      'noSmoking',
      'smokingAllowed'
    ]),

    sharedShopping: randomChoice([
      'individual',
      'shared',
      'flexible'
    ])
  };
}

// Konum ve bütçe tercihlerini oluşturur.
function generateSearchPreferences(location) {
  const minBudget = randomInt(6, 20) * 500;

  const maxBudget =
    minBudget + randomInt(4, 12) * 500;

  return {
    cityCode: location.cityCode,

    // Bazı kullanıcılar ilçe konusunda esnek.
    district: Math.random() < 0.25
      ? null
      : randomChoice(location.districts),

    minBudget: minBudget,
    maxBudget: maxBudget,

    housingStatus: randomChoice([
      'hasHome',
      'lookingForHome'
    ])
  };
}

// Benzersiz demo profil kimliği.
function generateId(index) {
  return PREFIX + String(index).padStart(3, '0');
}

// 100 adet sentetik profil oluşturur.
function generateProfiles() {
  const profiles = [];

  let index = 1;

  for (const location of locations) {
    for (let i = 0; i < location.count; i++) {
      const uid = generateId(index);

      profiles.push({
        uid: uid,

        displayName:
          randomChoice(names) + ' (Demo)',

        preferences:
          generateLifestylePreferences(),

        searchPreferences:
          generateSearchPreferences(location)
      });

      index++;
    }
  }

  return profiles;
}

// Belgenin bizim demo profilimiz olup olmadığını
// doğrular.
function isDemoProfile(document) {
  const data = document.data();

  return data?.uid === document.id
    && document.id.startsWith(PREFIX)
    && typeof data.displayName === 'string'
    && data.displayName.endsWith(' (Demo)');
}

async function main() {
  const profiles = generateProfiles();

  const mode = process.argv[2] ?? '--preview';

  // Ön izleme modunda Firebase'e bağlanılmaz.
  if (mode === '--preview') {
    console.table(
      profiles.map(profile => ({
        uid: profile.uid,
        name: profile.displayName,
        cityCode:
          profile.searchPreferences.cityCode,
        district:
          profile.searchPreferences.district,
        minBudget:
          profile.searchPreferences.minBudget,
        maxBudget:
          profile.searchPreferences.maxBudget,
        housingStatus:
          profile.searchPreferences.housingStatus
      }))
    );

    console.log(
      `${profiles.length} demo profil üretildi.`
    );

    console.log(
      'Firebase veritabanına henüz yazılmadı.'
    );

    return;
  }

  if (!['--apply', '--delete'].includes(mode)) {
    throw new Error('Geçersiz çalışma modu.');
  }

  // Canlı Firebase işlemleri için Admin SDK.
  const {
    initializeApp,
    applicationDefault,
    deleteApp
  } = await import('firebase-admin/app');

  const {
    getFirestore,
    FieldValue
  } = await import('firebase-admin/firestore');

  const app = initializeApp({
    credential: applicationDefault(),
    projectId: PROJECT_ID
  });

  try {
    const db = getFirestore(app);

    const references = profiles.map(profile =>
      db.collection('roommateProfiles')
        .doc(profile.uid)
    );

    const result = await db.runTransaction(
      async transaction => {
        const documents =
          await transaction.getAll(...references);

        let affected = 0;

        for (let i = 0; i < TOTAL_USERS; i++) {
          const document = documents[i];
          const reference = references[i];

          if (document.exists &&
              !isDemoProfile(document)) {
            throw new Error(
              `Beklenmeyen belge: ${document.id}`
            );
          }

          if (mode === '--apply') {
            // Mevcut kayıtların üzerine yazılmaz.
            if (document.exists) continue;

            transaction.create(reference, {
              ...profiles[i],

              updatedAt:
                FieldValue.serverTimestamp()
            });

            affected++;
          }

          if (mode === '--delete') {
            if (!document.exists) continue;

            transaction.delete(reference);

            affected++;
          }
        }

        return affected;
      }
    );

    if (mode === '--apply') {
      console.log(
        `${result} yeni demo profil eklendi.`
      );
    } else {
      console.log(
        `${result} demo profil silindi.`
      );
    }

  } finally {
    await deleteApp(app);
  }
}

main().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
