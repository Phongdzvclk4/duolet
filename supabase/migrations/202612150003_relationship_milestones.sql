-- Milestones count calendar days since pairing, independently of daily streak.
create table public.relationship_milestones (
  couple_id uuid not null references public.couples(id), milestone_key text not null,
  label text not null, due_date date not null, created_at timestamptz not null default now(),
  primary key(couple_id,milestone_key)
);
alter table public.relationship_milestones enable row level security;
create policy relationship_milestones_read on public.relationship_milestones for select to authenticated using(private.can_couple(couple_id));
revoke all on public.relationship_milestones from public,anon,authenticated;
grant select on public.relationship_milestones to authenticated;
create table private.anniversary_receipts (
  user_id uuid not null references public.profiles(id), couple_id uuid not null, milestone_key text not null,
  seen_at timestamptz not null default now(), primary key(user_id,couple_id,milestone_key),
  foreign key(couple_id,milestone_key) references public.relationship_milestones(couple_id,milestone_key) on delete cascade
);
revoke all on private.anniversary_receipts from public,anon,authenticated;
create function private.record_relationship_milestones(p_couple uuid) returns void
language plpgsql security definer set search_path='' as $$
declare start_day date; today date:=(now() at time zone 'Asia/Ho_Chi_Minh')::date;
begin
  select (created_at at time zone 'Asia/Ho_Chi_Minh')::date into start_day from public.couples where id=p_couple and status='ACTIVE';
  if not found then return; end if;
  insert into public.relationship_milestones(couple_id,milestone_key,label,due_date)
    select p_couple,k,label,due from (values
      ('days_10','10 ngày',start_day+9),('days_100','100 ngày',start_day+99),
      ('days_365','365 ngày',start_day+364),('days_1000','1000 ngày',start_day+999),
      ('years_5','5 năm',(start_day+interval '5 years')::date),
      ('years_6','6 năm',(start_day+interval '6 years')::date),
      ('years_7','7 năm',(start_day+interval '7 years')::date)
    ) as m(k,label,due) where due<=today on conflict do nothing;
end $$;
revoke all on function private.record_relationship_milestones(uuid) from public,anon,authenticated;
create function public.annrh_ack_anniversaries(p_keys text[]) returns jsonb
language plpgsql security definer set search_path='' as $$
declare uid uuid:=private.uid(); cid uuid:=private.current_couple();
begin
  if cid is null then raise exception 'Bạn chưa ghép đôi.'; end if;
  if p_keys is null or cardinality(p_keys) not between 1 and 7 then raise exception 'Mốc kỷ niệm không hợp lệ.'; end if;
  perform private.record_relationship_milestones(cid);
  if exists(select 1 from unnest(p_keys) k where not exists(select 1 from public.relationship_milestones m where m.couple_id=cid and m.milestone_key=k))
    then raise exception 'Chưa đạt mốc kỷ niệm này.'; end if;
  insert into private.anniversary_receipts(user_id,couple_id,milestone_key) select distinct uid,cid,k from unnest(p_keys) k on conflict do nothing;
  return '{"ok":true}'::jsonb;
end $$;
revoke all on function public.annrh_ack_anniversaries(text[]) from public,anon;
grant execute on function public.annrh_ack_anniversaries(text[]) to authenticated;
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
      'mediaType',p.media_type,'created',p.created_at,'coupleId',p.couple_id,'caption',p.caption,
      'reactions',coalesce((select jsonb_object_agg(r.user_id::text,r.emoji) from public.reactions r where r.post_id=p.id),'{}'::jsonb)) order by p.created_at)
      from (select * from public.posts where owner_id=uid or (cid is not null and couple_id=cid) order by created_at desc limit 500) p),'[]'::jsonb),
    'serverStreakCount',coalesce(c.streak_count,0),'serverLastCompleteDay',c.last_complete_day,
    'serverTodayKey',today,'serverTodayMembers',coalesce((select to_jsonb(member_ids) from public.couple_days where couple_id=cid and day_key=today),'[]'::jsonb)) into result;
  return result;
end $$;
