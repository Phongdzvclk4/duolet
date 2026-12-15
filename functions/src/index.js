import {initializeApp} from 'firebase-admin/app';
import {getFirestore} from 'firebase-admin/firestore';
import {getStorage} from 'firebase-admin/storage';
import {onCall, HttpsError} from 'firebase-functions/v2/https';
import {onDocumentCreated} from 'firebase-functions/v2/firestore';
import {getMessaging} from 'firebase-admin/messaging';
import {backend} from './backend.js';

initializeApp();
const db = getFirestore();
const api = backend(db, getStorage().bucket());
const region = 'asia-southeast1';
function callable(name) {
  return onCall({region, maxInstances: 10}, async request => {
    if (!request.auth) throw new HttpsError('unauthenticated', 'Bạn cần đăng nhập.');
    return api[name](request.auth.uid, request.data ?? {}, request.auth.token);
  });
}
export const ensureProfile = callable('ensureProfile');
export const updateProfile = callable('updateProfile');
export const createInvite = callable('createInvite');
export const acceptInvite = callable('acceptInvite');
export const unpair = callable('unpair');
export const findMatch = callable('findMatch');
export const cancelMatch = callable('cancelMatch');
export const sendMessage = callable('sendMessage');
export const publishPost = callable('publishPost');
export const reactPost = callable('reactPost');

export const notifyMessage = onDocumentCreated({region, document: 'couples/{coupleId}/messages/{messageId}', retry: true}, async event => {
  if (process.env.FUNCTIONS_EMULATOR === 'true' || !event.data) return;
  const couple = await db.doc(`couples/${event.params.coupleId}`).get();
  if (couple.data()?.status !== 'ACTIVE') return;
  const receiver = couple.data().memberIds.find(id => id !== event.data.data().senderId);
  const devices = await db.collection(`users/${receiver}/devices`).get();
  const tokens = devices.docs.map(d => d.data().fid).filter(t => typeof t === 'string');
  if (!tokens.length) return;
  // FCM is at-least-once; stable tag prevents duplicate visible notifications.
  const id = event.params.messageId;
  await getMessaging().sendEachForMulticast({fids: tokens.slice(0, 500),
    notification: {title: 'annrh', body: 'Bạn có tin nhắn mới.'},
    data: {coupleId: event.params.coupleId, messageId: id},
    android: {notification: {tag: id}}, apns: {headers: {'apns-collapse-id': id.slice(0, 64)}}});
});
