alter table public.pinboard_items add column revision integer not null default 1;
alter table public.pinboard_items add column updated_by uuid references public.profiles(id);

create function public.annrh_session() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare uid uuid:=private.uid(); cid uuid:=private.current_couple(); c public.couples; today date:=(now() at time zone 'Asia/Ho_Chi_Minh')::date; result jsonb;
begin
  select * into c from public.couples where id=cid;
  select jsonb_build_object('version',2,'selectedId',uid,'loggedIn',true,'offsetDays',0,'invites','[]'::jsonb,
    'profiles',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'birthday',p.birthday,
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

create function public.annrh_add_pin(p_id uuid,p_path text,p_expected_couple uuid,p_x double precision,p_y double precision) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); cid uuid:=private.current_couple(); old public.pinboard_items;
begin
  if cid is distinct from p_expected_couple then raise exception 'Không gian ảnh đã thay đổi.'; end if;
  if abs(p_x)>1000000 or abs(p_y)>1000000 then raise exception 'Vị trí không hợp lệ.'; end if;
  if cid is not null then perform 1 from public.couples where id=cid and status='ACTIVE' for update; end if;
  perform private.rate('pin',30,60);
  perform private.check_upload(p_path,uid,'image');
  select * into old from public.pinboard_items where id=p_id;
  if old.id is not null then
    if old.owner_id<>uid then raise exception 'Mã yêu cầu không hợp lệ.'; end if;
    return jsonb_build_object('id',p_id);
  end if;
  insert into public.pinboard_items(id,owner_id,couple_id,storage_path,x,y,updated_by) values(p_id,uid,cid,p_path,p_x,p_y,uid);
  return jsonb_build_object('id',p_id);
end $$;
create function public.annrh_move_pin(p_id uuid,p_x double precision,p_y double precision,p_scale double precision,p_rotation double precision) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); p public.pinboard_items;
begin
  select * into p from public.pinboard_items where id=p_id for update;
  if p.id is null or not (p.owner_id=uid or private.can_couple(p.couple_id)) then raise exception 'Không có quyền sửa ảnh.'; end if;
  if p.couple_id is not null and not private.can_couple(p.couple_id) then raise exception 'Kết nối đã kết thúc.'; end if;
  if abs(p_x)>1000000 or abs(p_y)>1000000 or abs(p_rotation)>100000 or p_scale not between 0.1 and 8 then raise exception 'Biến đổi không hợp lệ.'; end if;
  update public.pinboard_items set x=p_x,y=p_y,scale=p_scale,rotation=p_rotation,updated_by=uid,updated_at=clock_timestamp(),revision=revision+1 where id=p_id;
  return '{"ok":true}'::jsonb;
end $$;
create function public.annrh_delete_pin(p_id uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare p public.pinboard_items; uid uuid:=private.uid();
begin
  select * into p from public.pinboard_items where id=p_id for update;
  if p.id is null then return '{"ok":true}'::jsonb; end if;
  if p.owner_id<>uid then raise exception 'Chỉ người thêm ảnh được xóa.'; end if;
  delete from public.pinboard_items where id=p_id;
  return jsonb_build_object('ok',true,'path',p.storage_path);
end $$;
create function public.annrh_pins(p_scope uuid,p_paired boolean) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare uid uuid:=private.uid(); result jsonb;
begin
  if (p_paired and not private.can_couple(p_scope)) or (not p_paired and p_scope<>uid) then raise exception 'Không có quyền xem không gian ảnh.'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'coupleId',coalesce(p.couple_id,p.owner_id),'ownerId',p.owner_id,
    'imageRef','supabase:'||p.storage_path,'x',p.x,'y',p.y,'scale',p.scale,'rotation',p.rotation,
    'updatedBy',p.updated_by,'updatedAt',p.updated_at,'revision',p.revision) order by p.created_at),'[]'::jsonb) into result
    from public.pinboard_items p where (p_paired and p.couple_id=p_scope) or (not p_paired and p.owner_id=uid and p.couple_id is null);
  return result;
end $$;

create function public.annrh_save_game(p_couple uuid,p_room text,p_expected_revision integer,p_payload jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); c public.couples; old public.game_rooms; rev integer; result jsonb;
begin
  if not private.can_couple(p_couple) then raise exception 'Chỉ chơi với người đang ghép.'; end if;
  select * into c from public.couples where id=p_couple and status='ACTIVE' for update;
  if not found then raise exception 'Kết nối đã kết thúc.'; end if;
  if length(p_room) not between 1 and 100 or octet_length(p_payload::text)>131072 or jsonb_typeof(p_payload)<>'object' then raise exception 'Phòng chơi không hợp lệ.'; end if;
  if not (p_payload ?& array['hostId','guestId','turnUserId','kind','status','payload'])
    or p_payload->>'hostId' is null or p_payload->>'guestId' is null or p_payload->>'turnUserId' is null
    or p_payload->>'kind' is null or p_payload->>'status' is null
    or p_payload->>'kind' not in('battleship','caro','food_picker','truth_or_dare','couple_sync')
    or p_payload->>'status' not in('setup','playing','finished')
    or jsonb_typeof(p_payload->'payload') is distinct from 'object'
    or (p_payload->>'winnerId' is not null and p_payload->>'winnerId' not in(c.member_a::text,c.member_b::text))
    or not (p_payload->>'hostId' in(c.member_a::text,c.member_b::text)) or not (p_payload->>'guestId' in(c.member_a::text,c.member_b::text))
    or p_payload->>'hostId'=p_payload->>'guestId' or not (p_payload->>'turnUserId' in(c.member_a::text,c.member_b::text))
    then raise exception 'Người chơi không hợp lệ.'; end if;
  select * into old from public.game_rooms where couple_id=p_couple and room_id=p_room for update;
  rev:=coalesce(old.revision,0);
  if rev<>p_expected_revision then raise exception 'Bàn chơi vừa thay đổi. Hãy thử lại.' using errcode='40001'; end if;
  if old.couple_id is not null and (old.payload->>'hostId' is distinct from p_payload->>'hostId' or old.payload->>'guestId' is distinct from p_payload->>'guestId') then raise exception 'Không được đổi người chơi.'; end if;
  perform private.rate('game',120,60);
  result:=p_payload || jsonb_build_object('id',p_room,'coupleId',p_couple,'revision',rev+1,'updatedAt',clock_timestamp());
  insert into public.game_rooms(couple_id,room_id,revision,payload) values(p_couple,p_room,rev+1,result)
    on conflict(couple_id,room_id) do update set revision=excluded.revision,payload=excluded.payload,updated_at=clock_timestamp();
  return result;
end $$;
create function public.annrh_game(p_couple uuid,p_room text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.can_couple(p_couple) then raise exception 'Không có quyền xem bàn chơi.'; end if;
  return (select payload from public.game_rooms where couple_id=p_couple and room_id=p_room);
end $$;
revoke all on function public.annrh_session(),public.annrh_add_pin(uuid,text,uuid,double precision,double precision),
  public.annrh_move_pin(uuid,double precision,double precision,double precision,double precision),public.annrh_delete_pin(uuid),
  public.annrh_pins(uuid,boolean),public.annrh_save_game(uuid,text,integer,jsonb),public.annrh_game(uuid,text) from public,anon;
grant execute on function public.annrh_session(),public.annrh_add_pin(uuid,text,uuid,double precision,double precision),
  public.annrh_move_pin(uuid,double precision,double precision,double precision,double precision),public.annrh_delete_pin(uuid),
  public.annrh_pins(uuid,boolean),public.annrh_save_game(uuid,text,integer,jsonb),public.annrh_game(uuid,text) to authenticated;
