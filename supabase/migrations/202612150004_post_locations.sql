alter table public.posts add column location jsonb;

-- Preserve the existing upload/membership/streak transaction and idempotency.
alter function public.annrh_publish_post(uuid,text,uuid,text,text) rename to annrh_publish_post_base;
revoke all on function public.annrh_publish_post_base(uuid,text,uuid,text,text) from public,anon,authenticated;
create function public.annrh_publish_post(p_id uuid,p_path text,p_expected_couple uuid default null,
  p_caption text default '',p_media_type text default 'image',p_location jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); existed boolean; result jsonb;
begin
  if p_location is not null then
    if jsonb_typeof(p_location)<>'object' or
       jsonb_typeof(p_location->'latitude') is distinct from 'number' or
       jsonb_typeof(p_location->'longitude') is distinct from 'number' or
       jsonb_typeof(p_location->'label') is distinct from 'string' then
      raise exception 'Vị trí không hợp lệ.';
    end if;
    if (p_location->>'latitude')::numeric not between -90 and 90 or
       (p_location->>'longitude')::numeric not between -180 and 180 or
       length(btrim(p_location->>'label')) not between 1 and 120 or
       octet_length(p_location::text)>1000 then
      raise exception 'Vị trí không hợp lệ.';
    end if;
    p_location:=jsonb_build_object('latitude',p_location->'latitude','longitude',p_location->'longitude','label',btrim(p_location->>'label'));
  end if;
  perform pg_advisory_xact_lock(hashtextextended(uid::text,0));
  select exists(select 1 from public.posts where id=p_id) into existed;
  result:=public.annrh_publish_post_base(p_id,p_path,p_expected_couple,p_caption,p_media_type);
  if not existed then update public.posts set location=p_location where id=p_id and owner_id=uid; end if;
  return result;
end $$;
revoke all on function public.annrh_publish_post(uuid,text,uuid,text,text,jsonb) from public,anon;
grant execute on function public.annrh_publish_post(uuid,text,uuid,text,text,jsonb) to authenticated;

create or replace function public.annrh_session() returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid:=private.uid(); cid uuid:=private.current_couple(); c public.couples; today date:=(now() at time zone 'Asia/Ho_Chi_Minh')::date; result jsonb;
begin
  perform private.record_relationship_milestones(cid);
  select * into c from public.couples where id=cid;
  select jsonb_build_object('version',2,'selectedId',uid,'loggedIn',true,'offsetDays',0,'invites','[]'::jsonb,
    'anniversarySeen',coalesce((select jsonb_agg(uid::text||'|'||cid::text||'|'||r.milestone_key) from private.anniversary_receipts r where r.user_id=uid and r.couple_id=cid),'[]'::jsonb),
    'profiles',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'birthday',p.birthday,'gender',p.gender,
      'email',case when p.id=uid then (select email from auth.users where id=uid) else '' end))
      from public.profiles p where p.id=uid or (cid is not null and p.id in(c.member_a,c.member_b))),'[]'::jsonb),
    'couples',case when cid is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('id',cid,'members',array[c.member_a,c.member_b],
      'created',c.created_at,'systemMatched',c.mode='blind')) end,
    'events',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'coupleId',m.couple_id,'sender',m.sender_id,
      'sentAt',m.created_at,'kind','text','content',m.content,'replyToPost',m.reply_to_post) order by m.created_at)
      from (select * from public.messages where couple_id=cid order by created_at desc limit 200) m),'[]'::jsonb),
    'posts',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'owner',p.owner_id,'filename','supabase:'||p.storage_path,
      'mediaType',p.media_type,'created',p.created_at,'coupleId',p.couple_id,'caption',p.caption,'location',p.location,
      'reactions',coalesce((select jsonb_object_agg(r.user_id::text,r.emoji) from public.reactions r where r.post_id=p.id),'{}'::jsonb)) order by p.created_at)
      from (select * from public.posts where owner_id=uid or (cid is not null and couple_id=cid) order by created_at desc limit 500) p),'[]'::jsonb),
    'serverStreakCount',coalesce(c.streak_count,0),'serverLastCompleteDay',c.last_complete_day,
    'serverTodayKey',today,'serverTodayMembers',coalesce((select to_jsonb(member_ids) from public.couple_days where couple_id=cid and day_key=today),'[]'::jsonb)) into result;
  return result;
end $$;
