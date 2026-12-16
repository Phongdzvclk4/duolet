import {randomInt, randomUUID} from 'node:crypto';
import {Timestamp} from 'firebase-admin/firestore';
import {HttpsError} from 'firebase-functions/v2/https';

export const dayKey = (date) => new Intl.DateTimeFormat('en-CA', {
  timeZone: 'Asia/Ho_Chi_Minh', year: 'numeric', month: '2-digit', day: '2-digit'
}).format(date);
export const previousDay = (day) => new Date(Date.parse(`${day}T00:00:00Z`) - 86400000).toISOString().slice(0, 10);
const bad = (message, code = 'failed-precondition') => { throw new HttpsError(code, message); };
const text = (value, max = 2000) => {
  if (typeof value !== 'string' || !value.trim() || value.trim().length > max) bad('Nội dung không hợp lệ.', 'invalid-argument');
  return value.trim();
};
const requestId = (value) => {
  if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{8,100}$/.test(value)) bad('Thiếu mã yêu cầu hợp lệ.', 'invalid-argument');
  return value;
};

export function backend(db, bucket, clock = () => new Date()) {
  const user = (uid) => db.doc(`users/${uid}`);
  const couple = (id) => db.doc(`couples/${id}`);
  async function active(tx, uid) {
    const u = await tx.get(user(uid));
    if (!u.exists) bad('Hãy hoàn tất hồ sơ.');
    if (!u.data().activeCoupleId) bad('Bạn chưa ghép cặp.');
    const c = await tx.get(couple(u.data().activeCoupleId));
    if (!c.exists || c.data().status !== 'ACTIVE' || !c.data().memberIds.includes(uid)) bad('Cặp không còn hoạt động.', 'permission-denied');
    return c;
  }
  async function daily(tx, c, uid, now) {
    const day = dayKey(now);
    const ref = c.ref.collection('days').doc(day);
    const current = await tx.get(ref);
    const members = [...new Set([...(current.data()?.memberIds ?? []), uid])];
    const complete = c.data().memberIds.every(id => members.includes(id));
    const data = c.data();
    let count = data.streakCount ?? 0;
    if (complete && data.lastCompleteDay !== day) {
      count = data.lastCompleteDay === previousDay(day) ? count + 1 : 1;
    }
    return () => {
      tx.set(ref, {memberIds: members, complete, day});
      if (complete && data.lastCompleteDay !== day) tx.update(c.ref, {streakCount: count, lastCompleteDay: day});
    };
  }
  async function link(tx, a, b, mode, now) {
    const docs = await tx.getAll(user(a), user(b));
    if (a === b || docs.some(d => !d.exists || d.data().activeCoupleId)) bad('Một người đã ghép cặp hoặc hồ sơ chưa sẵn sàng.');
    const ref = couple(randomUUID());
    return {ref, write: () => {
      tx.create(ref, {memberIds: [a, b], status: 'ACTIVE', mode, timezone: 'Asia/Ho_Chi_Minh',
        createdAt: Timestamp.fromDate(now), streakCount: 0, lastCompleteDay: null});
      for (const uid of [a, b]) {
        tx.update(user(uid), {activeCoupleId: ref.id});
        tx.delete(db.doc(`matchQueue/${uid}`));
      }
    }};
  }
  return {
    async ensureProfile(uid, data, auth) {
      const name = text(data.name ?? auth.name ?? auth.email?.split('@')[0] ?? 'Bạn', 50);
      const birthday = data.birthday ?? null, gender = data.gender ?? null;
      if (birthday !== null && (typeof birthday !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(birthday) || isNaN(Date.parse(birthday)) || new Date(birthday).toISOString().slice(0,10) !== birthday || birthday < '1900-01-01' || birthday > dayKey(clock()))) bad('Ngày sinh không hợp lệ.', 'invalid-argument');
      if (gender !== null && !['male','female','other','undisclosed'].includes(gender)) bad('Giới tính không hợp lệ.', 'invalid-argument');
      await db.runTransaction(async tx => {
        const existing = await tx.get(user(uid));
        if (!existing.exists) tx.create(user(uid), {name, birthday, gender, activeCoupleId: null, createdAt: Timestamp.fromDate(clock())});
      });
      return {ok: true};
    },
    async updateProfile(uid, data) {
      const name = text(data.name, 50);
      const birthday = data.birthday ?? null;
      if (birthday !== null && (typeof birthday !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(birthday) || isNaN(Date.parse(birthday)) || birthday > dayKey(clock()))) bad('Ngày sinh không hợp lệ.', 'invalid-argument');
      await user(uid).update({name, birthday});
      return {ok: true};
    },
    async createInvite(uid) {
      const code = randomInt(100000, 1000000).toString();
      const now = clock();
      await db.runTransaction(async tx => {
        const u = await tx.get(user(uid));
        const ref = db.doc(`invites/${code}`);
        const collision = await tx.get(ref);
        if (!u.exists || u.data().activeCoupleId) bad('Hãy hủy cặp hiện tại trước.');
        if (collision.exists) bad('Vui lòng tạo lại mã.');
        tx.create(ref, {ownerId: uid, expiresAt: Timestamp.fromMillis(now.getTime() + 86400000), used: false});
      });
      return {code};
    },
    async acceptInvite(uid, data) {
      const code = text(data.code, 6);
      return db.runTransaction(async tx => {
        const invite = await tx.get(db.doc(`invites/${code}`));
        if (!invite.exists || invite.data().used || invite.data().expiresAt.toMillis() <= clock().getTime()) bad('Mã mời không tồn tại, đã dùng hoặc hết hạn.');
        const linked = await link(tx, uid, invite.data().ownerId, 'partner', clock());
        linked.write();
        tx.update(invite.ref, {used: true, coupleId: linked.ref.id});
        return {coupleId: linked.ref.id};
      });
    },
    async unpair(uid) {
      await db.runTransaction(async tx => {
        const me = await tx.get(user(uid));
        if (!me.exists) bad('Hồ sơ chưa sẵn sàng.');
        if (!me.data().activeCoupleId) return; // Safe when a committed request is retried.
        const c = await active(tx, uid);
        const users = await tx.getAll(...c.data().memberIds.map(user));
        tx.update(c.ref, {status: 'ENDED', endedAt: Timestamp.fromDate(clock())});
        for (const u of users) {
          if (u.data()?.activeCoupleId === c.id) tx.update(u.ref, {activeCoupleId: null});
          tx.delete(db.doc(`matchQueue/${u.id}`));
        }
      });
      return {ok: true};
    },
    async findMatch(uid) {
      const now = clock();
      return db.runTransaction(async tx => {
        const me = await tx.get(user(uid));
        if (!me.exists || me.data().activeCoupleId) bad('Bạn phải độc thân để tìm người ghép.');
        const queue = await tx.get(db.collection('matchQueue').where('expiresAt', '>', Timestamp.fromDate(now)).limit(20));
        const candidate = queue.docs.find(d => d.id !== uid);
        if (!candidate) {
          tx.set(db.doc(`matchQueue/${uid}`), {expiresAt: Timestamp.fromMillis(now.getTime() + 300000)});
          return {status: 'WAITING'};
        }
        const linked = await link(tx, uid, candidate.id, 'blind', now);
        linked.write();
        return {status: 'MATCHED', coupleId: linked.ref.id};
      });
    },
    async cancelMatch(uid) { await db.doc(`matchQueue/${uid}`).delete(); return {ok: true}; },
    async sendMessage(uid, data) {
      const id = requestId(data.requestId);
      const content = text(data.content);
      return db.runTransaction(async tx => {
        const c = await active(tx, uid);
        const ref = c.ref.collection('messages').doc(`${uid}_${id}`);
        const existing = await tx.get(ref);
        if (existing.exists) return {id: ref.id};
        let replyTo = null;
        if (data.replyToPost) {
          const post = await tx.get(db.doc(`posts/${text(data.replyToPost, 200)}`));
          if (!post.exists || post.data().ownerId === uid || post.data().coupleId !== c.id || !c.data().memberIds.includes(post.data().ownerId)) bad('Không được trả lời bài đăng này.', 'permission-denied');
          replyTo = post.id;
        }
        const now = clock();
        const writeDaily = await daily(tx, c, uid, now);
        tx.create(ref, {senderId: uid, content, kind: 'text', createdAt: Timestamp.fromDate(now), replyToPost: replyTo});
        writeDaily();
        return {id: ref.id};
      });
    },
    async publishPost(uid, data) {
      const id = requestId(data.requestId);
      const path = `uploads/${uid}/${id}/image.jpg`;
      const [metadata] = await bucket.file(path).getMetadata().catch(() => bad('Ảnh chưa được tải lên.'));
      if (!['image/jpeg', 'image/png', 'image/webp'].includes(metadata.contentType) || Number(metadata.size) > 15 * 1024 * 1024 || Number(metadata.size) <= 0) bad('Ảnh không hợp lệ.', 'invalid-argument');
      const caption = typeof data.caption === 'string' ? data.caption.trim().slice(0, 500) : '';
        const location = data.location ?? null;
        if (location !== null && (typeof location !== 'object' ||
          !Number.isFinite(location.latitude) || Math.abs(location.latitude) > 90 ||
          !Number.isFinite(location.longitude) || Math.abs(location.longitude) > 180 ||
          typeof location.label !== 'string' || !location.label.trim() || location.label.length > 120)) {
          bad('Vị trí không hợp lệ.', 'invalid-argument');
        }
      return db.runTransaction(async tx => {
        const ref = db.doc(`posts/${uid}_${id}`);
        const existing = await tx.get(ref);
        if (existing.exists) return {id: ref.id};
        const u = await tx.get(user(uid));
        if (!u.exists) bad('Hồ sơ chưa sẵn sàng.');
        const cid = u.data().activeCoupleId ?? null;
        if (cid !== (data.expectedCoupleId ?? null)) bad('Kết nối đã thay đổi. Hãy xác nhận lại trước khi đăng ảnh.');
        const now = clock();
        let writeDaily = () => {};
        if (cid) {
          const c = await active(tx, uid);
          writeDaily = await daily(tx, c, uid, now);
        }
          tx.create(ref, {ownerId: uid, coupleId: cid, storagePath: path, caption, location, reactions: {},
          createdAt: Timestamp.fromDate(now), dayKey: dayKey(now)});
        writeDaily();
        return {id: ref.id};
      });
    },
    async reactPost(uid, data) {
      const allowed = ['❤️', '🥰', '😂', '😮', '🥺', '🔥'];
      if (!allowed.includes(data.emoji) && data.emoji !== null) bad('Cảm xúc không hợp lệ.', 'invalid-argument');
      await db.runTransaction(async tx => {
        const c = await active(tx, uid);
        const p = await tx.get(db.doc(`posts/${text(data.postId, 200)}`));
        if (!p.exists || p.data().coupleId !== c.id || p.data().ownerId === uid || !c.data().memberIds.includes(p.data().ownerId)) bad('Chỉ thả cảm xúc ảnh của người đang ghép.', 'permission-denied');
        const reactions = {...p.data().reactions};
        if (data.emoji === null) delete reactions[uid]; else reactions[uid] = data.emoji;
        tx.update(p.ref, {reactions});
      });
      return {ok: true};
    }
  };
}
