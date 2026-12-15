-- Registration profile metadata is validated before the Auth transaction commits.
alter table public.profiles add column gender text check(gender in('male','female','other','undisclosed'));
create or replace function private.new_profile() returns trigger language plpgsql security definer set search_path = '' as $$
declare dob date; gender text:=new.raw_user_meta_data->>'gender'; raw_dob text:=new.raw_user_meta_data->>'birthday';
begin
  if raw_dob is not null then
    if raw_dob !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'Ngày sinh không hợp lệ.'; end if;
    dob:=raw_dob::date;
    if dob<date '1900-01-01' or dob>(clock_timestamp() at time zone 'Asia/Ho_Chi_Minh')::date then raise exception 'Ngày sinh không hợp lệ.'; end if;
  end if;
  if gender is not null and gender not in('male','female','other','undisclosed') then raise exception 'Giới tính không hợp lệ.'; end if;
  insert into public.profiles(id,name,birthday,gender) values(new.id,left(coalesce(nullif(btrim(new.raw_user_meta_data->>'name'),''),split_part(new.email,'@',1),'Bạn'),50),dob,gender);
  return new;
end $$;
create or replace function public.annrh_session() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare uid uuid:=private.uid(); cid uuid:=private.current_couple(); c public.couples; today date:=(now() at time zone 'Asia/Ho_Chi_Minh')::date; result jsonb;
begin
  select * into c from public.couples where id=cid;
  select jsonb_build_object('version',2,'selectedId',uid,'loggedIn',true,'offsetDays',0,'invites','[]'::jsonb,
    'profiles',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'birthday',p.birthday,'gender',p.gender,
      'email',case when p.id=uid then (select email from auth.users where id=uid) else '' end))
      from public.profiles p where p.id=uid or (cid is not null and p.id in(c.member_a,c.member_b))),'[]'::jsonb),
    'couples',case when cid is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('id',cid,'members',array[c.member_a,c.member_b],
      'created',c.created_at,'systemMatched',c.mode='blind')) end,
    'events',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'coupleId',m.couple_id,'sender',m.sender_id,
      'sentAt',m.created_at,'kind','text','content',m.content,'replyToPost',m.reply_to_post) order by m.created_at)
      from (select * from public.messages where couple_id=cid order by created_at desc limit 200) m),'[]'::jsonb),
    'posts',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'owner',p.owner_id,'filename','supabase:'||p.storage_path,
      'mediaType',p.media_type,'created',p.created_at,'coupleId',p.couple_id,'caption',p.caption,
      'reactions',coalesce((select jsonb_object_agg(r.user_id::text,r.emoji) from public.reactions r where r.post_id=p.id),'{}'::jsonb)) order by p.created_at)
      from (select * from public.posts where owner_id=uid or (cid is not null and couple_id=cid) order by created_at desc limit 500) p),'[]'::jsonb),
    'serverStreakCount',coalesce(c.streak_count,0),'serverLastCompleteDay',c.last_complete_day,
    'serverTodayKey',today,'serverTodayMembers',coalesce((select to_jsonb(member_ids) from public.couple_days where couple_id=cid and day_key=today),'[]'::jsonb)) into result;
  return result;
end $$;
