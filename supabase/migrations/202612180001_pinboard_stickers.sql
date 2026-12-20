alter table public.pinboard_items add column is_sticker boolean not null default false;
drop function public.annrh_add_pin(uuid,text,uuid,double precision,double precision);
create function public.annrh_add_pin(p_id uuid,p_path text,p_expected_couple uuid,p_x double precision,p_y double precision,p_is_sticker boolean default false) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); cid uuid:=private.current_couple(); old public.pinboard_items; media jsonb;
begin
  perform pg_advisory_xact_lock(hashtextextended(uid::text,0));
  if cid is distinct from p_expected_couple then raise exception 'Không gian ảnh đã thay đổi.'; end if;
  if abs(p_x)>1000000 or abs(p_y)>1000000 then raise exception 'Vị trí không hợp lệ.'; end if;
  if cid is not null then perform 1 from public.couples where id=cid and status='ACTIVE' for update; end if;
  select * into old from public.pinboard_items where id=p_id;
  if old.id is not null then
    if old.owner_id<>uid then raise exception 'Mã yêu cầu không hợp lệ.'; end if;
    return jsonb_build_object('id',p_id);
  end if;
  perform private.rate('pin',30,60);
  media:=private.check_upload(p_path,uid,'image');
  if p_is_sticker is true and media->>'mime' <> 'image/png' then raise exception 'Sticker phải là ảnh PNG.'; end if;
  insert into public.pinboard_items(id,owner_id,couple_id,storage_path,x,y,updated_by,is_sticker) values(p_id,uid,cid,p_path,p_x,p_y,uid,coalesce(p_is_sticker,false));
  return jsonb_build_object('id',p_id);
end $$;
revoke all on function public.annrh_add_pin(uuid,text,uuid,double precision,double precision,boolean) from public,anon;
grant execute on function public.annrh_add_pin(uuid,text,uuid,double precision,double precision,boolean) to authenticated;

create or replace function public.annrh_pins(p_scope uuid,p_paired boolean) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare uid uuid:=private.uid(); result jsonb;
begin
  if (p_paired and not private.can_couple(p_scope)) or (not p_paired and p_scope<>uid) then raise exception 'Không có quyền xem không gian ảnh.'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'coupleId',coalesce(p.couple_id,p.owner_id),'ownerId',p.owner_id,
    'imageRef','supabase:'||p.storage_path,'isSticker',p.is_sticker,'x',p.x,'y',p.y,'scale',p.scale,'rotation',p.rotation,
    'updatedBy',p.updated_by,'updatedAt',p.updated_at,'revision',p.revision) order by p.created_at),'[]'::jsonb) into result
    from public.pinboard_items p where (p_paired and p.couple_id=p_scope) or (not p_paired and p.owner_id=uid and p.couple_id is null);
  return result;
end $$;
