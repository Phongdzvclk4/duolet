import { readFile, writeFile, mkdir, rm } from 'node:fs/promises';
import { randomUUID, randomBytes } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import assert from 'node:assert/strict';

const config=JSON.parse(await readFile(new URL('../../config/supabase.local.json',import.meta.url),'utf8'));
const base=config.SUPABASE_URL, pub=config.SUPABASE_PUBLISHABLE_KEY;
const service=process.env.ANNRH_TEST_SERVICE_KEY;
if (!service) throw Error('Set ANNRH_TEST_SERVICE_KEY only in the test process; never in Flutter.');
const users=[], objects=[];
async function request(path,method='GET',body,token=service,key=service,contentType='application/json') {
  const res=await fetch(base+path,{method,headers:{apikey:key,Authorization:`Bearer ${token}`,'Content-Type':contentType},
    body:body===undefined?undefined:body instanceof Uint8Array?body:JSON.stringify(body)});
  const text=await res.text();
  let data; try { data=JSON.parse(text); } catch { data=text; }
  return {ok:res.ok,status:res.status,data};
}
async function rpc(u,name,args={}) {
  const r=await request(`/rest/v1/rpc/${name}`,'POST',args,u.token,pub);
  if (!r.ok) throw Error(`${name}: ${r.status} ${r.data.message??r.data.error??'failed'}`);
  return r.data;
}
const run=randomUUID().slice(0,8);
const signupFixture={email:`signup-${run}@annrh-test.invalid`,password:randomBytes(24).toString('hex')};
try {
  for (const name of ['An','Binh','Chi']) {
    const email=`smoke-${run}-${name.toLowerCase()}@annrh-test.invalid`,password=randomBytes(24).toString('hex');
    const result=await request('/auth/v1/signup','POST',{email,password,data:{name:`Kiểm thử ${name}`,birthday:'2000-05-20',gender:'female'}},pub,pub);
    assert.equal(result.ok,true,`public signup: ${result.status}`);
    const u={id:result.data.user.id,email,password}; users.push(u);
    assert.ok(result.data.access_token,'Public signup must immediately return a session without email confirmation.');
    const login=await request('/auth/v1/token?grant_type=password','POST',{email,password},pub,pub);
    assert.equal(login.ok,true,`login: ${login.status}`);u.token=login.data.access_token;
    const profile=(await rpc(u,'annrh_session')).profiles.find(p=>p.id===u.id);
    assert.equal(profile.birthday,'2000-05-20'); assert.equal(profile.gender,'female');
  }
  console.log('PASS live public signup without email / immediate session / birth date and gender');
  const wrong=await request('/auth/v1/token?grant_type=password','POST',{email:users[0].email,password:'WrongPassword123!'},pub,pub);
  assert.equal(wrong.ok,false); assert.equal(wrong.data.error_code,'invalid_credentials');
  const [a,b,c]=users;
  if (process.argv.includes('--android') || process.argv.includes('--dart-client') || process.argv.includes('--web-client')) {
    const fixture=new URL('../../config/supabase-test.local.json',import.meta.url);
    await writeFile(fixture,JSON.stringify({...config,TEST_EMAIL_A:a.email,TEST_PASSWORD_A:a.password,
      TEST_EMAIL_B:b.email,TEST_PASSWORD_B:b.password,
      TEST_REG_EMAIL:signupFixture.email,TEST_REG_PASSWORD:signupFixture.password}));
    try {
      const flutterEnv={...process.env}; delete flutterEnv.ANNRH_TEST_SERVICE_KEY;
      const device=process.env.ANNRH_TEST_DEVICE??'emulator-5554';
      if (!/^emulator-\d+$/.test(device)) throw Error('Invalid Android test device ID.');
      const command=process.argv.includes('--web-client')
        ? 'flutter test --platform chrome --wasm test/web_media_test.dart --dart-define=LIVE_SUPABASE_TEST=true --dart-define-from-file=config/supabase-test.local.json'
        : process.argv.includes('--dart-client')
        ? 'flutter test test/live_supabase_regression_test.dart --dart-define=LIVE_SUPABASE_TEST=true --dart-define-from-file=config/supabase-test.local.json'
        : `flutter test integration_test/supabase_flow_test.dart -d ${device} --dart-define-from-file=config/supabase-test.local.json${process.argv.includes('--registration-only')?' --plain-name Registration:':''}`;
      const test=spawnSync('cmd.exe',['/d','/s','/c',command],
        {cwd:new URL('../../',import.meta.url),env:flutterEnv,stdio:'inherit',timeout:600000});
      assert.equal(test.status,0,'Flutter Supabase integration');
    } finally { await rm(fixture,{force:true}); }
  }
  const code=(await rpc(a,'annrh_create_invite')).code;
  const joined=await rpc(b,'annrh_accept_invite',{p_code:code}); const cid=joined.coupleId;
  assert.ok(cid);
  await rpc(a,'annrh_send_message',{p_id:randomUUID(),p_content:'Chào từ API thật',p_reply_to:null});
  await rpc(b,'annrh_send_message',{p_id:randomUUID(),p_content:'Streak cùng nhau',p_reply_to:null});
  assert.equal((await rpc(a,'annrh_session')).serverStreakCount,1);
  console.log('PASS live Auth / pairing / chat / server streak');
  const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aC1sAAAAASUVORK5CYII=','base64');
  const id=randomUUID(),path=`${a.id}/${id}.png`;
  const upload=await request(`/storage/v1/object/annrh-media/${path}`,'POST',png,a.token,pub,'image/png');
  assert.equal(upload.ok,true,`upload: ${upload.status}`); objects.push(path);
  await rpc(a,'annrh_publish_post',{p_id:id,p_path:path,p_expected_couple:cid,p_caption:'API thật',p_media_type:'image'});
  await rpc(b,'annrh_react',{p_post:id,p_emoji:'❤️'});
  await rpc(b,'annrh_send_message',{p_id:randomUUID(),p_content:'Trả lời ảnh',p_reply_to:id});
  const session=await rpc(b,'annrh_session'); assert.equal(session.posts.find(p=>p.id===id).reactions[b.id],'❤️');
  assert.equal((await request('/functions/v1/media-download','POST',{path},b.token,pub)).ok,true);
  assert.equal((await request('/functions/v1/media-download','POST',{path},c.token,pub)).ok,false);
  const direct=await request(`/rest/v1/couples?id=eq.${cid}`,'PATCH',{streak_count:999},a.token,pub);assert.equal(direct.ok,false);
  console.log('PASS live private Storage / reaction / story reply / direct-write protection');
  const stickerId=randomUUID(),stickerPath=`${a.id}/${stickerId}.png`;
  const stickerUpload=await request(`/storage/v1/object/annrh-media/${stickerPath}`,'POST',png,a.token,pub,'image/png');
  assert.equal(stickerUpload.ok,true,`sticker upload: ${stickerUpload.status}`);
  objects.push(stickerPath);
  await rpc(a,'annrh_add_pin',{p_id:stickerId,p_path:stickerPath,p_expected_couple:cid,p_x:120,p_y:350,p_is_sticker:true});
  const savedSticker=(await rpc(b,'annrh_pins',{p_scope:cid,p_paired:true})).find(p=>p.id===stickerId);
  assert.equal(savedSticker.isSticker,true);
  assert.equal((await request('/functions/v1/media-download','POST',{path:stickerPath},b.token,pub)).ok,true);
  assert.equal((await request('/functions/v1/media-download','POST',{path:stickerPath},c.token,pub)).ok,false);
  console.log('PASS live sticker upload / partner Canvas / private download');
  if (process.argv.includes('--browser')) {
    const fixture=new URL('../../config/browser-test.local.json',import.meta.url);
    const done=new URL('../.temp/browser-smoke.done',import.meta.url);
    await mkdir(new URL('../.temp/',import.meta.url),{recursive:true});
    await rm(done,{force:true});
    await writeFile(fixture,JSON.stringify({email:b.email,password:b.password}));
    console.log('Browser fixtures ready (credentials only in ignored config file)');
    try {
      const deadline=Date.now()+8*60*1000;
      while(Date.now()<deadline) {
        try { await readFile(done); break; } catch { await new Promise(resolve=>setTimeout(resolve,500)); }
      }
    } finally { await rm(fixture,{force:true}); await rm(done,{force:true}); }
  }
  await rpc(a,'annrh_unpair');
  assert.equal((await request('/functions/v1/media-download','POST',{path:stickerPath},b.token,pub)).ok,false);
  assert.equal((await rpc(b,'annrh_session')).posts.length,0);
  assert.equal((await request('/functions/v1/media-download','POST',{path},b.token,pub)).ok,false);
  await rpc(a,'annrh_find_match'); await rpc(c,'annrh_find_match');
  assert.equal((await rpc(a,'annrh_session')).couples[0].systemMatched,true);
  console.log('PASS live revocation / opt-in stranger matching');
} finally {
  if (process.argv.includes('--android')) {
    const listed=await request('/auth/v1/admin/users?page=1&per_page=100');
    if (listed.ok) {
      const fixtureUser=listed.data.users?.find(u=>u.email===signupFixture.email);
      if (fixtureUser) users.push({id:fixtureUser.id});
    }
  }
  // Include objects created by the native Flutter integration, scoped to fixture IDs.
  for (const u of users) {
    const listed=await request('/storage/v1/object/list/annrh-media','POST',{prefix:u.id,limit:100});
    if (listed.ok) for (const object of listed.data) objects.push(`${u.id}/${object.name}`);
  }
  if (objects.length) {
    const del=await request('/storage/v1/object/annrh-media','DELETE',{prefixes:[...new Set(objects)]});
    assert.equal(del.ok,true,'cleanup Storage');
  }
  if (users.length) {
    const ids=users.map(u=>`'${u.id}'::uuid`).join(',');
    // Only IDs returned by the Admin API in this run; no pre-existing users.
    const filter=`select id from public.couples where member_a in(${ids}) or member_b in(${ids})`;
    const sql=`begin;
      delete from private.anniversary_receipts where couple_id in(${filter});
      delete from public.relationship_milestones where couple_id in(${filter});
      delete from public.reactions where user_id in(${ids}) or post_id in(select id from public.posts where owner_id in(${ids}));
      delete from public.messages where couple_id in(${filter});
      delete from public.couple_days where couple_id in(${filter});
      delete from public.game_rooms where couple_id in(${filter});
      delete from public.pinboard_items where owner_id in(${ids});
      delete from public.posts where owner_id in(${ids});
      delete from public.active_links where user_id in(${ids});
      delete from private.invites where owner_id in(${ids}) or used_by in(${ids});
      delete from private.match_queue where user_id in(${ids});
      delete from private.rate_limits where user_id in(${ids});
      delete from public.couples where member_a in(${ids}) or member_b in(${ids});
      commit;`;
    await mkdir(new URL('../.temp/',import.meta.url),{recursive:true});
    const file=new URL('../.temp/cloud-smoke-cleanup.sql',import.meta.url);
    await writeFile(file,sql);
    const ref=new URL(base).hostname.split('.')[0];
    const cleanup=spawnSync(process.platform==='win32'?'cmd.exe':'npx',process.platform==='win32'
      ?['/d','/s','/c',`npx.cmd --yes supabase db query --remote=${ref} --file supabase/.temp/cloud-smoke-cleanup.sql --yes`]
      :['--yes','supabase','db','query',`--remote=${ref}`,'--file','supabase/.temp/cloud-smoke-cleanup.sql','--yes'],
      {cwd:new URL('../../',import.meta.url),encoding:'utf8',env:process.env});
    if (cleanup.status!==0) throw Error('Cleanup SQL failed; inspect generated ID-scoped cleanup file.');
    for (const u of users) assert.equal((await request(`/auth/v1/admin/users/${u.id}`,'DELETE')).ok,true,'cleanup test user');
    console.log('PASS live test data cleaned up');
  }
}
