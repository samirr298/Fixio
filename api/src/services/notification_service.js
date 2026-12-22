export async function sendUserNotification({
  db,
  messaging,
  fieldValue,
  recipientUid,
  title,
  body,
  eventType,
  emergencyRequestId,
}) {
  if (!recipientUid || typeof recipientUid !== 'string') return [];
  const now = fieldValue.serverTimestamp();
  await db
    .collection('users')
    .doc(recipientUid)
    .collection('notifications')
    .add({
      recipientUid,
      title,
      message: body,
      eventType,
      emergencyRequestId,
      createdAt: now,
      read: false,
    });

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
      emergencyRequestId: emergencyRequestId ?? '',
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
