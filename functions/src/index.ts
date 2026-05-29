import * as admin from "firebase-admin";
import {getAuth} from "firebase-admin/auth";
import {FieldValue} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {onCall, HttpsError, onRequest} from "firebase-functions/v2/https";
import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {auth} from "firebase-functions/v1";

admin.initializeApp();

const db = admin.firestore();

/** Seeds `users/{uid}` when a Firebase Auth account is created. */
export const onUserCreate = auth.user().onCreate(async (user) => {
  await getAuth().setCustomUserClaims(user.uid, {
    role: "authenticated",
  });

  await db.collection("users").doc(user.uid).set(
    {
      email: user.email ?? "",
      displayName: user.displayName ?? "",
      photoUrl: user.photoURL ?? "",
      username: "",
      profileComplete: false,
      createdAt: FieldValue.serverTimestamp(),
    },
    {merge: true},
  );
  logger.info("Created user profile", {uid: user.uid});
});

/** Callable stub for split-bill creation (Fase 5–6). */
export const createBill = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required.");
  }
  logger.info("createBill called", {uid: request.auth.uid});
  return {status: "not_implemented"};
});

/** HTTP webhook stub for Xendit callbacks (Fase 6). */
export const xenditWebhook = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }
  logger.info("xenditWebhook received (stub)");
  res.status(501).json({status: "not_implemented"});
});

/** Callable stub to cancel an active bill (Fase 6). */
export const cancelBill = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required.");
  }
  return {status: "not_implemented"};
});

/** Sends push notifications when a new chat message is created. */
export const onNewMessage = onDocumentCreated("chats/{chatId}/messages/{messageId}", async (event) => {
  const snapshot = event.data;
  if (!snapshot) return;

  const msgData = snapshot.data();
  const senderId = msgData.senderId;
  const chatId = event.params.chatId;

  // Get chat document to find participants
  const chatDoc = await db.collection("chats").doc(chatId).get();
  if (!chatDoc.exists) return;

  const chatData = chatDoc.data();
  if (!chatData) return;

  const memberIds = chatData.memberIds as string[] | undefined;
  if (!memberIds || !Array.isArray(memberIds)) return;

  // Get sender's name
  const senderDoc = await db.collection("users").doc(senderId).get();
  const senderName = senderDoc.data()?.displayName || "Seseorang";

  const chatTitle = chatData.type === "group" ? (chatData.title || "Grup") : senderName;

  // Find receivers
  const receiverIds = memberIds.filter((id) => id !== senderId);
  if (receiverIds.length === 0) return;

  // Collect all FCM tokens
  const tokens: string[] = [];
  for (const rid of receiverIds) {
    const rDoc = await db.collection("users").doc(rid).get();
    const rData = rDoc.data();
    if (rData && Array.isArray(rData.fcmTokens)) {
      tokens.push(...rData.fcmTokens);
    }
  }

  if (tokens.length === 0) return;

  const payload: admin.messaging.MulticastMessage = {
    tokens,
    notification: {
      title: chatTitle,
      body: chatData.type === "group" ? `${senderName} mengirim pesan` : "Pesan baru",
    },
    data: {
      chatId: chatId,
    },
  };

  try {
    const response = await admin.messaging().sendEachForMulticast(payload);
    logger.info(`FCM: sent to ${tokens.length} tokens. Success: ${response.successCount}, Fail: ${response.failureCount}`);
  } catch (error) {
    logger.error("Error sending FCM", error);
  }
});
