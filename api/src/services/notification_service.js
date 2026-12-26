export async function sendUserNotification({
  db,
  messaging,
  fieldValue,
  recipientUid,
  title,
  body,
  eventType,
  emergencyRequestId,
  bookingId,
  notificationId,
}) {
  if (!recipientUid || typeof recipientUid !== 'string') return [];
  const now = fieldValue.serverTimestamp();
  const notification = {
    recipientUid,
    title,
    message: body,
    eventType,
    createdAt: now,
    read: false,
  };
  if (emergencyRequestId != null) {
    notification.emergencyRequestId = emergencyRequestId;
  }
  if (bookingId != null) notification.bookingId = bookingId;
  const notificationsRef = db
    .collection('users')
    .doc(recipientUid)
    .collection('notifications');
  if (typeof notificationId === 'string' && notificationId.trim().length > 0) {
    await notificationsRef.doc(notificationId).set(notification);
  } else {
    await notificationsRef.add(notification);
  }

  if (!messaging) return [];
  const tokensSnapshot = await db
    .collection('users')
    .doc(recipientUid)
    .collection('deviceTokens')
    .get();
  const tokens = tokensSnapshot.docs
    .map((document) => document.data().token)
    .filter((token) => typeof token === 'string' && token.length > 0);
  if (tokens.length === 0) return [];

  const response = await messaging.sendEachForMulticast({
    tokens,
    notification: { title, body },
    data: {
      ...(emergencyRequestId == null
        ? {}
        : { emergencyRequestId }),
      ...(bookingId == null ? {} : { bookingId }),
      eventType,
    },
  });

  await Promise.all(
    response.responses.flatMap((result, index) => {
      const errorCode = result.error?.code ?? '';
      if (
        errorCode.includes('registration-token-not-registered') ||
        errorCode.includes('invalid-registration-token')
      ) {
        return [tokensSnapshot.docs[index].ref.delete()];
      }
      return [];
    }),
  );
  return response.responses;
}
