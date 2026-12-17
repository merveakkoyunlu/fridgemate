
const {initializeApp, applicationDefault} = require("firebase-admin/app");
const {getFirestore} = require("firebase-admin/firestore");
const {getMessaging} = require("firebase-admin/messaging");

initializeApp({
  credential: applicationDefault(),
  projectId: "fridgemate-a0ad7",
});

const db = getFirestore();

// Kullanıcıya sistem bildirimi gönder.
async function sendNotification(userId, title, body) {
  if (!userId) return;

  const devices = await db
      .collection("users")
      .doc(userId)
      .collection("pushDevices")
      .get();

  for (const device of devices.docs) {
    const fid = device.data().installationId;

    if (typeof fid !== "string" ||
        !/^[A-Za-z0-9_-]{22}$/.test(fid)) continue;

    try {
      await getMessaging().send({
        fid: fid,
        notification: {
          title: title,
          body: body,
        },
        android: {
          priority: "high",
          notification: {
            channelId: "fridgemate_high_importance",
          },
        },
      });

      console.log("Bildirim gönderildi:", title);
    } catch (error) {
      console.error("Bildirim hatası:", error.message);
    }
  }
}

// Yeni olayları dinle, eski kayıtlar için bildirim gönderme.
function watch(query, handler) {
  let initialized = false;
  const previous = new Map();

  query.onSnapshot((snapshot) => {
    for (const change of snapshot.docChanges()) {
      const path = change.doc.ref.path;
      const oldData = previous.get(path);
      const data = change.doc.data();

      if (change.type === "removed") {
        previous.delete(path);
        continue;
      }

      previous.set(path, data);

      if (initialized) {
        handler(change, data, oldData).catch(console.error);
      }
    }

    initialized = true;
  }, console.error);
}

// Mesaj bildirimleri.
watch(db.collectionGroup("messages"), async (change, message) => {
  if (change.type !== "added") return;

  const path = change.doc.ref.path.split("/");

  if (path.length !== 4 || path[0] !== "roommateRequests") return;

  const doc = await change.doc.ref.parent.parent.get();

  if (!doc.exists) return;

  const request = doc.data();

  if (request.status !== "accepted") return;

  let receiverId;

  if (message.senderId === request.senderId) {
    receiverId = request.receiverId;
  } else if (message.senderId === request.receiverId) {
    receiverId = request.senderId;
  } else {
    return;
  }

  await sendNotification(
      receiverId,
      "FridgeMate",
      "Yeni bir mesajınız var.",
  );
});

// Tanışma isteği bildirimleri.
watch(db.collection("roommateRequests"), async (change, request) => {
  if (change.type !== "added" || request.status !== "pending") return;

  await sendNotification(
      request.receiverId,
      "Tanışma İsteği",
      "Yeni bir tanışma isteğiniz var.",
  );
});

// Görev bildirimleri.
watch(db.collectionGroup("tasks"), async (change, task, oldData) => {
  const path = change.doc.ref.path.split("/");

  if (path.length !== 4 || path[0] !== "houses") return;

  if (!task.assignedTo || task.status !== "pending") return;

  if (oldData && oldData.assignedTo === task.assignedTo) return;

  await sendNotification(
      task.assignedTo,
      "Yeni Görev",
      "Size yeni bir görev atandı.",
  );
});

console.log("FridgeMate bildirim sunucusu başlatıldı.");
