-- New backend. No Firebase/local data is copied implicitly.
create schema if not exists private;
create extension if not exists pgcrypto with schema extensions;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 50),
  birthday date check (birthday <= current_date),
  updated_at timestamptz not null default now()
);
create table public.couples (
  id uuid primary key default gen_random_uuid(),
  member_a uuid not null references public.profiles(id),
  member_b uuid not null references public.profiles(id),
  mode text not null default 'partner' check (mode in ('partner','blind')),
  status text not null default 'ACTIVE' check (status in ('ACTIVE','ENDED')),
  created_at timestamptz not null default now(), ended_at timestamptz,
  streak_count integer not null default 0 check (streak_count >= 0), last_complete_day date,
  check (member_a < member_b)
);
-- The primary key is the database-level maximum-one-active-couple invariant.
create table public.active_links (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  couple_id uuid not null references public.couples(id)
);
create table private.invites (
  code text primary key, owner_id uuid not null references public.profiles(id),
  expires_at timestamptz not null, used_by uuid, couple_id uuid
);
create table private.match_queue (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  expires_at timestamptz not null
);
create table private.rate_limits (
  user_id uuid not null, action text not null, window_start bigint not null, count integer not null,
  primary key(user_id, action)
);
create table public.posts (
  id uuid primary key, owner_id uuid not null references public.profiles(id),
  couple_id uuid references public.couples(id), storage_path text not null unique,
  media_type text not null check (media_type in ('image','video')),
  content_type text not null, bytes bigint not null check (bytes > 0 and bytes <= 52428800),
  caption text not null default '' check (length(caption) <= 500),
  created_at timestamptz not null default now(), day_key date not null
);
create index posts_owner_created on public.posts(owner_id, created_at desc);
create index posts_couple_created on public.posts(couple_id, created_at desc);
create table public.messages (
  id uuid primary key, couple_id uuid not null references public.couples(id),
  sender_id uuid not null references public.profiles(id),
  content text not null check (length(btrim(content)) between 1 and 2000),
  reply_to_post uuid references public.posts(id), created_at timestamptz not null default now()
);
create index messages_couple_created on public.messages(couple_id, created_at desc);
create table public.reactions (
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id),
  emoji text not null check (emoji in ('❤️','🥰','😂','😮','🥺','🔥')),
  updated_at timestamptz not null default now(), primary key(post_id, user_id)
);
create table public.couple_days (
  couple_id uuid not null references public.couples(id), day_key date not null,
  member_ids uuid[] not null default '{}', complete boolean not null default false,
  primary key(couple_id, day_key)
);
create table public.pinboard_items (
  id uuid primary key, owner_id uuid not null references public.profiles(id),
  couple_id uuid references public.couples(id), storage_path text not null unique,
  x double precision not null, y double precision not null,
  scale double precision not null default 1 check (scale between 0.1 and 8),
  rotation double precision not null default 0,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.game_rooms (
  couple_id uuid not null references public.couples(id), room_id text not null,
  revision integer not null default 0, payload jsonb not null,
  updated_at timestamptz not null default now(), primary key(couple_id, room_id)
);

create function private.uid() returns uuid language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Bạn cần đăng nhập.' using errcode='28000'; end if;
  return auth.uid();
end $$;
create function private.current_couple() returns uuid language sql stable security definer set search_path = '' as $$
  select l.couple_id from public.active_links l join public.couples c on c.id=l.couple_id
    where l.user_id=auth.uid() and c.status='ACTIVE'
$$;
create function private.can_couple(cid uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and exists(select 1 from public.active_links l join public.couples c on c.id=l.couple_id
    where l.user_id=auth.uid() and l.couple_id=cid and c.status='ACTIVE' and auth.uid() in(c.member_a,c.member_b))
$$;
create function private.can_post(pid uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and exists(select 1 from public.posts p
    where p.id=pid and (p.owner_id=auth.uid() or private.can_couple(p.couple_id)))
$$;
create function private.can_profile(uid uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select uid=auth.uid() or exists(select 1 from public.couples c
    where c.id=private.current_couple() and uid in(c.member_a,c.member_b))
$$;
create function private.rate(action_name text, max_count integer, seconds integer) returns void
language plpgsql security definer set search_path = '' as $$
declare n integer; w bigint := floor(extract(epoch from clock_timestamp())/seconds);
begin
  insert into private.rate_limits(user_id,action,window_start,count) values(private.uid(),action_name,w,1)
  on conflict(user_id,action) do update set window_start=w,
    count=case when private.rate_limits.window_start=w then private.rate_limits.count+1 else 1 end returning count into n;
  if n>max_count then raise exception 'Bạn thao tác quá nhanh. Hãy thử lại sau.' using errcode='P0001'; end if;
end $$;
create function private.lock_users(a uuid,b uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(least(a,b)::text,0));
  perform pg_advisory_xact_lock(hashtextextended(greatest(a,b)::text,0));
end $$;
create function private.link(a uuid,b uuid,kind text) returns uuid language plpgsql security definer set search_path = '' as $$
declare cid uuid := gen_random_uuid();
begin
  if a=b then raise exception 'Không thể ghép với chính mình.'; end if;
  perform private.lock_users(a,b);
  if exists(select 1 from public.active_links where user_id in(a,b)) then raise exception 'Một người đã có cặp. Hãy hủy cặp trước.'; end if;
  insert into public.couples(id,member_a,member_b,mode) values(cid,least(a,b),greatest(a,b),kind);
  insert into public.active_links(user_id,couple_id) values(a,cid),(b,cid);
  delete from private.match_queue where user_id in(a,b);
  update public.profiles set updated_at=clock_timestamp() where id in(a,b);
  return cid;
end $$;
create function private.interact(cid uuid,uid uuid) returns void language plpgsql security definer set search_path = '' as $$
declare d date := (clock_timestamp() at time zone 'Asia/Ho_Chi_Minh')::date; c public.couples; members uuid[]; done boolean;
begin
  select * into c from public.couples where id=cid for update;
  if c.status<>'ACTIVE' or uid not in(c.member_a,c.member_b) then raise exception 'Cặp không còn hoạt động.'; end if;
  insert into public.couple_days(couple_id,day_key,member_ids) values(cid,d,array[uid]) on conflict do nothing;
  select array_agg(distinct x) into members from public.couple_days cd cross join lateral unnest(cd.member_ids || array[uid]) x where cd.couple_id=cid and cd.day_key=d;
  done := c.member_a=any(members) and c.member_b=any(members);
  update public.couple_days set member_ids=members,complete=done where couple_id=cid and day_key=d;
  if done and c.last_complete_day is distinct from d then
    update public.couples set streak_count=case when c.last_complete_day=d-1 then c.streak_count+1 else 1 end,last_complete_day=d where id=cid;
  end if;
end $$;

create function private.new_profile() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles(id,name) values(new.id,left(coalesce(nullif(btrim(new.raw_user_meta_data->>'name'),''),split_part(new.email,'@',1),'Bạn'),50));
  return new;
end $$;
create trigger annrh_profile after insert on auth.users for each row execute function private.new_profile();

create function public.annrh_ensure_profile(p_name text default null) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles(id,name) select private.uid(),left(coalesce(nullif(btrim(p_name),''),split_part(u.email,'@',1),'Bạn'),50) from auth.users u where u.id=private.uid() on conflict do nothing;
  return '{"ok":true}'::jsonb;
end $$;
create function public.annrh_update_profile(p_name text,p_birthday date default null) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.rate('profile',20,60);
  if length(btrim(p_name)) not between 1 and 50 then raise exception 'Tên từ 1 đến 50 ký tự.'; end if;
  update public.profiles set name=btrim(p_name),birthday=p_birthday,updated_at=clock_timestamp() where id=private.uid();
  return '{"ok":true}'::jsonb;
end $$;
create function public.annrh_create_invite() returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); v_code text;
begin
  perform private.rate('invite',10,60);
  perform pg_advisory_xact_lock(hashtextextended(uid::text,0));
  if exists(select 1 from public.active_links where user_id=uid) then raise exception 'Hãy hủy cặp hiện tại trước.'; end if;
  delete from private.invites where owner_id=uid and used_by is null;
  loop
    v_code := ((('x'||encode(extensions.gen_random_bytes(4),'hex'))::bit(32)::bigint % 900000)+100000)::text;
    insert into private.invites values(v_code,uid,clock_timestamp()+interval '24 hours',null,null) on conflict do nothing;
    exit when found;
  end loop;
  return jsonb_build_object('code',v_code);
end $$;
create function public.annrh_accept_invite(p_code text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); i private.invites; cid uuid;
begin
  perform private.rate('accept',20,60);
  select * into i from private.invites where code=btrim(p_code);
  if i.code is null or i.expires_at<=clock_timestamp() then return jsonb_build_object('error','Mã mời không tồn tại hoặc hết hạn.'); end if;
  if i.owner_id=uid then return jsonb_build_object('error','Không thể ghép với chính mình.'); end if;
  perform private.lock_users(uid,i.owner_id);
  select * into i from private.invites where code=btrim(p_code) for update;
  if not found then return jsonb_build_object('error','Mã mời đã thay đổi. Hãy xin mã mới.'); end if;
  if i.used_by=uid and private.can_couple(i.couple_id) then return jsonb_build_object('coupleId',i.couple_id); end if;
  if i.used_by is not null or i.expires_at<=clock_timestamp() then return jsonb_build_object('error','Mã đã được dùng hoặc hết hạn.'); end if;
  if exists(select 1 from public.active_links where user_id in(uid,i.owner_id)) then return jsonb_build_object('error','Một người đã ghép cặp.'); end if;
  cid:=private.link(uid,i.owner_id,'partner');
  update private.invites set used_by=uid,couple_id=cid where code=i.code;
  return jsonb_build_object('coupleId',cid);
end $$;
create function public.annrh_unpair() returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); cid uuid; c public.couples;
begin
  cid:=private.current_couple();
  if cid is null then return '{"ok":true}'::jsonb; end if;
  select * into c from public.couples where id=cid;
  perform private.lock_users(c.member_a,c.member_b);
  update public.couples set status='ENDED',ended_at=clock_timestamp() where id=cid and status='ACTIVE';
  delete from public.active_links where couple_id=cid;
  delete from private.match_queue where user_id in(c.member_a,c.member_b);
  update public.profiles set updated_at=clock_timestamp() where id in(c.member_a,c.member_b);
  return '{"ok":true}'::jsonb;
end $$;
create function public.annrh_find_match() returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); mate uuid; cid uuid;
begin
  perform private.rate('match',10,60);
  -- Serialize the very small MVP matching queue; ordinary pairing still locks users.
  perform pg_advisory_xact_lock(8121934001);
  if exists(select 1 from public.active_links where user_id=uid) then raise exception 'Bạn đã ghép cặp.'; end if;
  select q.user_id into mate from private.match_queue q where q.user_id<>uid and q.expires_at>clock_timestamp()
    and not exists(select 1 from public.active_links l where l.user_id=q.user_id) order by q.expires_at limit 1;
  if mate is null then
    insert into private.match_queue values(uid,clock_timestamp()+interval '5 minutes') on conflict(user_id) do update set expires_at=excluded.expires_at;
    return '{"status":"WAITING"}'::jsonb;
  end if;
  cid:=private.link(uid,mate,'blind');
  return jsonb_build_object('status','MATCHED','coupleId',cid);
end $$;
create function public.annrh_cancel_match() returns jsonb language plpgsql security definer set search_path = '' as $$
begin delete from private.match_queue where user_id=private.uid(); return '{"ok":true}'::jsonb; end $$;

create function public.annrh_send_message(p_id uuid,p_content text,p_reply_to uuid default null) returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); cid uuid:=private.current_couple(); old public.messages; p public.posts;
begin
  if cid is null then raise exception 'Bạn chưa ghép cặp.'; end if;
  perform 1 from public.couples where id=cid and status='ACTIVE' for update;
  if not found then raise exception 'Kết nối đã kết thúc.'; end if;
  select * into old from public.messages where id=p_id;
  if old.id is not null then
    if old.sender_id<>uid or old.couple_id<>cid then raise exception 'Mã yêu cầu không hợp lệ.'; end if;
    return jsonb_build_object('id',old.id);
  end if;
  perform private.rate('message',60,60);
  if p_reply_to is not null then
    select * into p from public.posts where id=p_reply_to;
    if p.id is null or p.couple_id is distinct from cid or p.owner_id=uid then raise exception 'Không được trả lời bài đăng này.'; end if;
  end if;
  insert into public.messages(id,couple_id,sender_id,content,reply_to_post) values(p_id,cid,uid,btrim(p_content),p_reply_to);
  perform private.interact(cid,uid);
  return jsonb_build_object('id',p_id);
end $$;
create function private.check_upload(path text,uid uuid,media text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare meta jsonb; mime text; size bigint;
begin
  if split_part(path,'/',1)<>uid::text or path like '%..%' then raise exception 'Đường dẫn tải lên không hợp lệ.'; end if;
  select metadata into meta from storage.objects where bucket_id='annrh-media' and name=path;
  if meta is null then raise exception 'File chưa được tải lên.'; end if;
  mime:=meta->>'mimetype'; size:=(meta->>'size')::bigint;
  if media is null or mime is null or size is null or size<=0 or size>52428800 or
    (media='image' and (mime not in('image/jpeg','image/png','image/webp') or size>15728640)) or
    (media='video' and mime not in('video/mp4','video/quicktime')) or media not in('image','video')
    then raise exception 'Ảnh/video không hợp lệ hoặc quá dung lượng.'; end if;
  return jsonb_build_object('mime',mime,'bytes',size);
end $$;
create function public.annrh_publish_post(p_id uuid,p_path text,p_expected_couple uuid default null,p_caption text default '',p_media_type text default 'image') returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); cid uuid; old public.posts; meta jsonb;
begin
  perform pg_advisory_xact_lock(hashtextextended(uid::text,0));
  select * into old from public.posts where id=p_id;
  if old.id is not null then
    if old.owner_id<>uid then raise exception 'Mã yêu cầu không hợp lệ.'; end if;
    return jsonb_build_object('id',old.id);
  end if;
  cid:=private.current_couple();
  if cid is distinct from p_expected_couple then raise exception 'Kết nối đã thay đổi. Hãy xác nhận lại trước khi đăng.'; end if;
  if cid is not null then perform 1 from public.couples where id=cid and status='ACTIVE' for update; end if;
  perform private.rate('post',20,60);
  meta:=private.check_upload(p_path,uid,p_media_type);
  insert into public.posts(id,owner_id,couple_id,storage_path,media_type,content_type,bytes,caption,day_key)
    values(p_id,uid,cid,p_path,p_media_type,meta->>'mime',(meta->>'bytes')::bigint,btrim(p_caption),(clock_timestamp() at time zone 'Asia/Ho_Chi_Minh')::date);
  if cid is not null then perform private.interact(cid,uid); end if;
  return jsonb_build_object('id',p_id);
end $$;
create function public.annrh_react(p_post uuid,p_emoji text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); cid uuid:=private.current_couple(); p public.posts;
begin
  if cid is null then raise exception 'Bạn chưa ghép cặp.'; end if;
  perform 1 from public.couples where id=cid and status='ACTIVE' for update;
  if not found then raise exception 'Kết nối đã kết thúc.'; end if;
  select * into p from public.posts where id=p_post;
  if p.id is null or p.couple_id is distinct from cid or p.owner_id=uid then raise exception 'Chỉ thả cảm xúc bài của người đang ghép.'; end if;
  perform private.rate('reaction',60,60);
  if p_emoji is null then delete from public.reactions where post_id=p_post and user_id=uid;
  else insert into public.reactions(post_id,user_id,emoji) values(p_post,uid,p_emoji) on conflict(post_id,user_id) do update set emoji=excluded.emoji,updated_at=clock_timestamp(); end if;
  return '{"ok":true}'::jsonb;
end $$;

-- SELECT only: clients cannot rewrite memberships, timestamps, ownership or streak.
alter table public.profiles enable row level security;
alter table public.couples enable row level security;
alter table public.active_links enable row level security;
alter table public.posts enable row level security;
alter table public.messages enable row level security;
alter table public.reactions enable row level security;
alter table public.couple_days enable row level security;
alter table public.pinboard_items enable row level security;
alter table public.game_rooms enable row level security;
create policy profiles_read on public.profiles for select to authenticated using(private.can_profile(id));
create policy couples_read on public.couples for select to authenticated using(private.can_couple(id));
create policy links_read on public.active_links for select to authenticated using(user_id=auth.uid());
create policy posts_read on public.posts for select to authenticated using(owner_id=auth.uid() or private.can_couple(couple_id));
create policy messages_read on public.messages for select to authenticated using(private.can_couple(couple_id));
create policy reactions_read on public.reactions for select to authenticated using(private.can_post(post_id));
create policy days_read on public.couple_days for select to authenticated using(private.can_couple(couple_id));
create policy pinboard_read on public.pinboard_items for select to authenticated using(owner_id=auth.uid() or private.can_couple(couple_id));
create policy games_read on public.game_rooms for select to authenticated using(private.can_couple(couple_id));
revoke all on public.profiles,public.couples,public.active_links,public.posts,public.messages,public.reactions,public.couple_days,public.pinboard_items,public.game_rooms from anon,authenticated;
grant select on public.profiles,public.couples,public.active_links,public.posts,public.messages,public.reactions,public.couple_days,public.pinboard_items,public.game_rooms to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values
  ('annrh-media','annrh-media',false,52428800,array['image/jpeg','image/png','image/webp','video/mp4','video/quicktime'])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;
create function private.can_media(path text) returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and (split_part(path,'/',1)=auth.uid()::text or
    exists(select 1 from public.posts p where p.storage_path=path and private.can_couple(p.couple_id)) or
    exists(select 1 from public.pinboard_items p where p.storage_path=path and private.can_couple(p.couple_id)))
$$;
create policy annrh_upload on storage.objects for insert to authenticated with check(bucket_id='annrh-media' and (storage.foldername(name))[1]=auth.uid()::text);
create policy annrh_download on storage.objects for select to authenticated using(bucket_id='annrh-media' and private.can_media(name));
create policy annrh_remove_unused on storage.objects for delete to authenticated using(bucket_id='annrh-media' and (storage.foldername(name))[1]=auth.uid()::text
  and not exists(select 1 from public.posts p where p.storage_path=name)
  and not exists(select 1 from public.pinboard_items p where p.storage_path=name));

revoke all on all functions in schema private from public,anon,authenticated;
grant execute on function private.current_couple(),private.can_couple(uuid),private.can_post(uuid),private.can_profile(uuid),private.can_media(text) to authenticated;
revoke all on function public.annrh_ensure_profile(text),public.annrh_update_profile(text,date),public.annrh_create_invite(),public.annrh_accept_invite(text),
  public.annrh_unpair(),public.annrh_find_match(),public.annrh_cancel_match(),public.annrh_send_message(uuid,text,uuid),
  public.annrh_publish_post(uuid,text,uuid,text,text),public.annrh_react(uuid,text) from public,anon;
grant execute on function public.annrh_ensure_profile(text),public.annrh_update_profile(text,date),public.annrh_create_invite(),public.annrh_accept_invite(text),
  public.annrh_unpair(),public.annrh_find_match(),public.annrh_cancel_match(),public.annrh_send_message(uuid,text,uuid),
  public.annrh_publish_post(uuid,text,uuid,text,text),public.annrh_react(uuid,text) to authenticated;

do $$ declare t text; begin
  foreach t in array array['profiles','couples','active_links','posts','messages','reactions','couple_days','pinboard_items','game_rooms'] loop
    if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t)
      then execute format('alter publication supabase_realtime add table public.%I',t); end if;
  end loop;
end $$;
