import EmbeddedPostgres from 'embedded-postgres';
import { Client } from 'pg';
import assert from 'node:assert/strict';
import { readFile, readdir } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import { fileURLToPath } from 'node:url';

// Real PostgreSQL with minimal Supabase-managed schemas, not a mocked RPC engine.
const db = new EmbeddedPostgres({
  databaseDir: fileURLToPath(new URL(`.pg-${Date.now()}`, import.meta.url)),
  user: 'postgres', password: 'test-only-local', port: 55439,
  persistent: false, autoRehydrateSymlinks: true,
  initdbFlags: ['--encoding=UTF8', '--locale=C'],
  onLog: () => {}, onError: () => {},
});
let admin;
const clients = [];
try {
  await db.initialise(); await db.start();
  admin = new Client({host:'127.0.0.1',port:55439,user:'postgres',password:'test-only-local',database:'postgres'});
  await admin.connect();
  await admin.query(`
    create role anon; create role authenticated;
    create schema auth; create schema storage; create schema extensions;
    create table auth.users(id uuid primary key,email text,raw_user_meta_data jsonb default '{}');
    create function auth.uid() returns uuid language sql stable as $$
      select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
    grant usage on schema auth,storage to authenticated,anon;
    grant execute on function auth.uid() to authenticated,anon;
    create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
    create table storage.objects(id uuid default gen_random_uuid() primary key,bucket_id text,name text,metadata jsonb);
    create function storage.foldername(text) returns text[] language sql immutable as $$select string_to_array($1,'/')$$;
    alter table storage.objects enable row level security;
    grant select,insert,update,delete on storage.objects to authenticated;
    create publication supabase_realtime;
  `);
  for (const file of (await readdir(new URL('../migrations/',import.meta.url))).sort()) {
    await admin.query(await readFile(new URL(`../migrations/${file}`,import.meta.url),'utf8'));
  }
  console.log('PASS migrations applied on PostgreSQL 17');
  async function user(label) {
    const id=randomUUID();
    await admin.query('insert into auth.users(id,email,raw_user_meta_data) values($1,$2,$3)',[id,`${label}@test.local`,JSON.stringify({name:label,birthday:'2000-05-20',gender:'female'})]);
    const c=new Client({host:'127.0.0.1',port:55439,user:'postgres',password:'test-only-local',database:'postgres'});
    await c.connect(); clients.push(c);
    await c.query('set role authenticated');
    await c.query("select set_config('request.jwt.claim.sub',$1,false)",[id]);
    return {id,c,rpc:async(name,args=[]) => (await c.query(`select public.${name}(${args.map((_,i)=>`$${i+1}`).join(',')}) as result`,args)).rows[0].result};
  }
  const [a,b,c,d]=await Promise.all(['An','Binh','Chi','Dung'].map(user));
  const profile=(await a.rpc('annrh_session')).profiles.find(p=>p.id===a.id);
  assert.equal(profile.birthday,'2000-05-20'); assert.equal(profile.gender,'female');
  for (const bad of [{birthday:'2999-01-01'},{birthday:'2000-02-30'},{gender:'invalid'}]) {
    await assert.rejects(admin.query('insert into auth.users(id,email,raw_user_meta_data) values($1,$2,$3)',
      [randomUUID(),'invalid@test.local',JSON.stringify({name:'Invalid',...bad})]));
  }
  console.log('PASS registration birth date / gender / server validation');
  const code=(await a.rpc('annrh_create_invite')).code;
  const joins=await Promise.allSettled([b.rpc('annrh_accept_invite',[code]),c.rpc('annrh_accept_invite',[code])]);
  const good=joins.filter(j=>j.status==='fulfilled'&&!j.value.error);
  assert.equal(good.length,1);
  const links=(await admin.query('select * from public.active_links')).rows;
  assert.equal(links.length,2); assert.equal(new Set(links.map(l=>l.user_id)).size,2);
  const partner=links.some(l=>l.user_id===b.id)?b:c, outsider=partner===b?c:b;
  const cid=links[0].couple_id;
  console.log('PASS concurrent pairing / maximum one ACTIVE pair');
  const mid=randomUUID();
  await a.rpc('annrh_send_message',[mid,'Xin chào',null]);
  await a.rpc('annrh_send_message',[mid,'Xin chào',null]);
  assert.equal((await admin.query('select count(*)::int n from public.messages')).rows[0].n,1);
  await partner.rpc('annrh_send_message',[randomUUID(),'Chào bạn',null]);
  await partner.rpc('annrh_send_message',[randomUUID(),'Lần nữa',null]);
  assert.equal((await a.rpc('annrh_session')).serverStreakCount,1);
  await assert.rejects(outsider.rpc('annrh_send_message',[randomUUID(),'Xâm nhập',null]));
  assert.equal((await outsider.c.query('select * from public.messages')).rowCount,0);
  await assert.rejects(a.c.query('update public.couples set streak_count=999'));
  console.log('PASS idempotent chat / streak once per day / RLS write protection');
  const pid=randomUUID(),path=`${a.id}/${pid}.jpg`;
  await admin.query("insert into storage.objects(bucket_id,name,metadata) values('annrh-media',$1,$2)",[path,JSON.stringify({mimetype:'image/jpeg',size:1024})]);
  const location={latitude:21.0285,longitude:105.8542,label:'Hà Nội'};
  for (const invalid of [{...location,latitude:91},{...location,longitude:'bad'},{...location,label:''},[]]) {
    await assert.rejects(a.rpc('annrh_publish_post',[pid,path,cid,'Kỷ niệm','image',invalid]));
  }
  await assert.rejects(a.rpc('annrh_publish_post_base',[pid,path,cid,'Kỷ niệm','image']));
  await a.rpc('annrh_publish_post',[pid,path,cid,'Kỷ niệm','image',location]);
  await a.rpc('annrh_publish_post',[pid,path,cid,'Kỷ niệm','image']);
  assert.equal((await partner.rpc('annrh_session')).posts.length,1);
  assert.deepEqual((await partner.rpc('annrh_session')).posts[0].location,location);
  assert.equal((await partner.c.query('select * from storage.objects where name=$1',[path])).rowCount,0);
  assert.equal(await partner.rpc('annrh_media_access',[path]),true);
  assert.equal((await outsider.c.query('select * from storage.objects where name=$1',[path])).rowCount,0);
  await partner.rpc('annrh_react',[pid,'❤️']);
  await partner.rpc('annrh_send_message',[randomUUID(),'Đẹp quá',pid]);
  await assert.rejects(outsider.rpc('annrh_react',[pid,'❤️']));
  await assert.rejects(a.c.query("delete from storage.objects where name=$1 returning *",[path]).then(r=>{assert.equal(r.rowCount,1)}));
  const vid=randomUUID(),vp=`${a.id}/${vid}.mp4`;
  await admin.query("insert into storage.objects(bucket_id,name,metadata) values('annrh-media',$1,$2)",[vp,JSON.stringify({mimetype:'video/mp4',size:2048})]);
  await a.rpc('annrh_publish_post',[vid,vp,cid,'Video','video']);
  assert.equal((await a.rpc('annrh_session')).posts.find(p=>p.id===vid).mediaType,'video');
  console.log('PASS private image/video metadata / reactions / replies / immutable storage');
  const pin=randomUUID(),pinPath=`${a.id}/${pin}.jpg`;
  await admin.query("insert into storage.objects(bucket_id,name,metadata) values('annrh-media',$1,$2)",[pinPath,JSON.stringify({mimetype:'image/jpeg',size:2000})]);
  await a.rpc('annrh_add_pin',[pin,pinPath,cid,100,200]);
  await partner.rpc('annrh_move_pin',[pin,300,400,1.5,0.2]);
  const pins=await a.rpc('annrh_pins',[cid,true]);
  assert.equal(pins[0].x,300); assert.equal(pins[0].revision,2);
  assert.equal(pins[0].isSticker,false);
  await assert.rejects(a.rpc('annrh_add_pin',[randomUUID(),pinPath,cid,100,200,true]));
  const sticker=randomUUID(),stickerPath=`${a.id}/${sticker}.png`;
  await admin.query("insert into storage.objects(bucket_id,name,metadata) values('annrh-media',$1,$2)",[stickerPath,JSON.stringify({mimetype:'image/png',size:1000})]);
  await a.rpc('annrh_add_pin',[sticker,stickerPath,cid,100,200,true]);
  await a.rpc('annrh_add_pin',[sticker,stickerPath,cid,500,600,false]);
  const sharedSticker=(await partner.rpc('annrh_pins',[cid,true])).find(p=>p.id===sticker);
  assert.equal(sharedSticker.isSticker,true);
  assert.equal(sharedSticker.x,100);
  assert.equal(await partner.rpc('annrh_media_access',[stickerPath]),true);
  assert.equal(await outsider.rpc('annrh_media_access',[stickerPath]),false);
  const variant=randomUUID(),hdPath=`${a.id}/${variant}.jpg`,thumb=`${a.id}/${variant}-ab.jpg`;
  for (const name of [hdPath,thumb]) {
    await admin.query("insert into storage.objects(bucket_id,name,metadata) values('annrh-media',$1,$2)",
      [name,JSON.stringify({mimetype:'image/jpeg',size:4096})]);
  }
  await assert.rejects(a.rpc('annrh_add_pin',[variant,hdPath,cid,600,1200,false,pinPath,0x883355]));
  await a.rpc('annrh_add_pin',[variant,hdPath,cid,600,1200,false,thumb,0x883355]);
  assert.equal(await partner.rpc('annrh_media_access',[thumb]),true);
  assert.equal(await outsider.rpc('annrh_media_access',[thumb]),false);
  assert.equal((await a.c.query('delete from storage.objects where name=$1',[thumb])).rowCount,0);
  assert.equal((await partner.rpc('annrh_move_pin',[variant,1200,1800,1.25,0.3])).revision,2);
  const optimized=(await partner.rpc('annrh_pins',[cid,true])).find(p=>p.id===variant);
  assert.deepEqual([optimized.thumbnailRef,optimized.dominantColor,optimized.normalizedX,optimized.normalizedY],
    ['supabase:'+thumb,0x883355,0.5,0.75]);
  assert.equal((await a.rpc('annrh_delete_pin',[variant])).thumbnailPath,thumb);
  assert.equal(await partner.rpc('annrh_media_access',[thumb]),false);
  assert.equal((await a.c.query('delete from storage.objects where name=$1',[thumb])).rowCount,1);
  await assert.rejects(outsider.rpc('annrh_pins',[cid,true]));
  await assert.rejects(partner.rpc('annrh_delete_pin',[pin]));
  const room={id:'caro',coupleId:cid,kind:'caro',status:'playing',hostId:a.id,guestId:partner.id,
    turnUserId:a.id,winnerId:null,payload:{board:Array(225).fill(null)}};
  await a.rpc('annrh_save_game',[cid,'caro',0,room]);
  await assert.rejects(partner.rpc('annrh_save_game',[cid,'caro',0,room]));
  await assert.rejects(a.rpc('annrh_save_game',[cid,'bad',0,{}]));
  assert.equal((await partner.rpc('annrh_game',[cid,'caro'])).revision,1);
  await assert.rejects(outsider.rpc('annrh_game',[cid,'caro']));
  console.log('PASS shared pin transforms / owner-only delete / game revisions / malformed payload');
  // Advance the persisted aggregate instead of trusting a client-supplied day.
  await admin.query("update public.couples set last_complete_day=(clock_timestamp() at time zone 'Asia/Ho_Chi_Minh')::date-1,streak_count=4 where id=$1",[cid]);
  await admin.query('delete from public.couple_days where couple_id=$1',[cid]);
  await a.rpc('annrh_send_message',[randomUUID(),'Hôm nay',null]);
  await partner.rpc('annrh_send_message',[randomUUID(),'Cùng nhau',null]);
  assert.equal((await a.rpc('annrh_session')).serverStreakCount,5);
  await admin.query("update public.couples set last_complete_day=(clock_timestamp() at time zone 'Asia/Ho_Chi_Minh')::date-2 where id=$1",[cid]);
  await admin.query('delete from public.couple_days where couple_id=$1',[cid]);
  await a.rpc('annrh_send_message',[randomUUID(),'Sau bỏ ngày',null]);
  await partner.rpc('annrh_send_message',[randomUUID(),'Bắt đầu lại',null]);
  const snapshot=await a.rpc('annrh_session');
  assert.equal(snapshot.serverStreakCount,1);
  assert.equal(snapshot.serverTodayKey,(await admin.query("select (clock_timestamp() at time zone 'Asia/Ho_Chi_Minh')::date::text d")).rows[0].d);
  assert.equal(snapshot.profiles.find(p=>p.id===partner.id).email,'');
  console.log('PASS consecutive streak / reset after missing day / server UTC+7 day / private email');
  await admin.query("update public.couples set created_at=((now() at time zone 'Asia/Ho_Chi_Minh')::date-9)::timestamp at time zone 'Asia/Ho_Chi_Minh' where id=$1",[cid]);
  await a.rpc('annrh_session');
  assert.equal((await a.c.query('select * from public.relationship_milestones')).rowCount,1);
  await a.rpc('annrh_ack_anniversaries',[['days_10']]);
  await a.rpc('annrh_ack_anniversaries',[['days_10']]);
  assert.equal((await a.rpc('annrh_session')).anniversarySeen.length,1);
  assert.equal((await partner.rpc('annrh_session')).anniversarySeen.length,0);
  await assert.rejects(a.rpc('annrh_ack_anniversaries',[['days_100']]));
  await assert.rejects(outsider.rpc('annrh_ack_anniversaries',[['days_10']]));
  assert.equal((await outsider.c.query('select * from public.relationship_milestones')).rowCount,0);
  await admin.query("update public.couples set created_at=((now() at time zone 'Asia/Ho_Chi_Minh')::date-interval '7 years') at time zone 'Asia/Ho_Chi_Minh' where id=$1",[cid]);
  await a.rpc('annrh_session'); await a.rpc('annrh_session');
  assert.equal((await a.c.query('select * from public.relationship_milestones')).rowCount,7);
  console.log('PASS anniversaries / seven milestones / per-user receipts / idempotency / RLS');
  await a.rpc('annrh_unpair');
  assert.equal((await partner.rpc('annrh_session')).posts.length,0);
  assert.equal((await partner.c.query('select * from storage.objects where name=$1',[path])).rowCount,0);
  await assert.rejects(partner.rpc('annrh_send_message',[randomUUID(),'Còn gửi được?',null]));
  await assert.rejects(partner.rpc('annrh_move_pin',[pin,1,2,1,0]));
  await assert.rejects(partner.rpc('annrh_game',[cid,'caro']));
  assert.equal(await partner.rpc('annrh_media_access',[path]),false);
  assert.equal((await a.rpc('annrh_session')).posts.length,2);
  console.log('PASS unpair revokes former partner access; owner retains own media');
  await outsider.rpc('annrh_find_match'); await d.rpc('annrh_find_match');
  assert.equal((await outsider.rpc('annrh_session')).couples[0].systemMatched,true);
  console.log('PASS opt-in stranger matching');
  await outsider.rpc('annrh_unpair');
  await outsider.rpc('annrh_find_match'); await outsider.rpc('annrh_cancel_match');
  const next=await d.rpc('annrh_find_match'); assert.equal(next.status,'WAITING');
  console.log('PASS cancelled stranger match cannot be selected');
} finally {
  await Promise.all(clients.map(c=>c.end())); await admin?.end(); await db.stop();
}
