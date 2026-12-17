
const {setGlobalOptions} = require("firebase-functions/v2");
const {
  onDocumentCreated,
  onDocumentWritten,
} = require("firebase-functions/v2/firestore");

const {initializeApp} = require("firebase-admin/app");
const {getFirestore} = require("firebase-admin/firestore");
const {getMessaging} = require("firebase-admin/messaging");

initializeApp();

setGlobalOptions({maxInstances: 3});

const db = getFirestore();

// Ortak bildirim gönderme fonksiyonu.
const sendNotification = async (userId, title, body) => {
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

    // Yerel testte gerçek bildirim gönderme.
    if (process.env.FUNCTIONS_EMULATOR === "true" ||
        process.env.FIRESTORE_EMULATOR_HOST) {
      console.log("Test bildirimi:", title, body);
      continue;
    }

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

      console.log("Bildirim gönderildi.");
    } catch (error) {
      console.error("Bildirim hatası:", error.code);
    }
  }
};

// 1. Yeni mesaj bildirimi.
exports.onNewMessage = onDocumentCreated(
    "roommateRequests/{requestId}/messages/{messageId}",
    async (event) => {
      const message = event.data ? event.data.data() : null;

      if (!message) return;

      const requestDoc = await db
          .collection("roommateRequests")
          .doc(event.params.requestId)
          .get();

      if (!requestDoc.exists) return;

      const request = requestDoc.data();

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
    },
);

// 2. Yeni tanışma isteği bildirimi.
exports.onNewRoommateRequest = onDocumentCreated(
    "roommateRequests/{requestId}",
    async (event) => {
      const request = event.data ? event.data.data() : null;

      if (!request || request.status !== "pending") return;

      await sendNotification(
          request.receiverId,
          "Tanışma İsteği",
          "Yeni bir tanışma isteğiniz var.",
      );
    },
);

// 3. Yeni görev atama bildirimi.
exports.onTaskAssigned = onDocumentWritten(
    "houses/{houseId}/tasks/{taskId}",
    async (event) => {
      if (!event.data || !event.data.after.exists) return;

      const before = event.data.before.data();
      const after = event.data.after.data();

      if (!after.assignedTo || after.status !== "pending") return;

      // Görev atanan kişi değişmediyse bildirim gönderme.
      if (before && before.assignedTo === after.assignedTo) return;

      await sendNotification(
          after.assignedTo,
          "Yeni Görev",
          "Size yeni bir görev atandı.",
      );
    },
);
