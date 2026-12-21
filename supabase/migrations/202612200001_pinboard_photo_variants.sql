alter table public.pinboard_items
  add column thumbnail_path text,
  add column dominant_color integer,
  add column normalized_x double precision generated always as (x / 2400.0) stored,
  add column normalized_y double precision generated always as (y / 2400.0) stored;
create index pinboard_thumbnail_path_idx on public.pinboard_items(thumbnail_path) where thumbnail_path is not null;
drop function public.annrh_add_pin(uuid,text,uuid,double precision,double precision,boolean);

create function public.annrh_add_pin(p_id uuid,p_path text,p_expected_couple uuid,p_x double precision,p_y double precision,p_is_sticker boolean default false,p_thumbnail_path text default null,p_color integer default null) returns jsonb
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
  if p_thumbnail_path is not null then
    if p_is_sticker is true or p_path is distinct from (uid::text||'/'||p_id::text||'.jpg') or
       p_thumbnail_path is distinct from (uid::text||'/'||p_id::text||'-ab.jpg') or
       media->>'mime' <> 'image/jpeg' or (media->>'bytes')::bigint > 491520 or
       p_color is null or p_color not between 0 and 16777215 then
      raise exception 'Phiên bản ảnh không hợp lệ.';
    end if;
    media:=private.check_upload(p_thumbnail_path,uid,'image');
    if media->>'mime' <> 'image/jpeg' or (media->>'bytes')::bigint > 49152 then
      raise exception 'Ảnh thu nhỏ không hợp lệ.';
    end if;
  elsif p_color is not null then
    raise exception 'Thiếu ảnh thu nhỏ.';
  end if;
  insert into public.pinboard_items(id,owner_id,couple_id,storage_path,x,y,updated_by,is_sticker,thumbnail_path,dominant_color) values(p_id,uid,cid,p_path,p_x,p_y,uid,coalesce(p_is_sticker,false),p_thumbnail_path,p_color);
  return jsonb_build_object('id',p_id);
end $$;
revoke all on function public.annrh_add_pin(uuid,text,uuid,double precision,double precision,boolean,text,integer) from public,anon;
grant execute on function public.annrh_add_pin(uuid,text,uuid,double precision,double precision,boolean,text,integer) to authenticated;

create or replace function public.annrh_pins(p_scope uuid,p_paired boolean) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare uid uuid:=private.uid(); result jsonb;
begin
  if (p_paired and not private.can_couple(p_scope)) or (not p_paired and p_scope<>uid) then raise exception 'Không có quyền xem không gian ảnh.'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'coupleId',coalesce(p.couple_id,p.owner_id),'ownerId',p.owner_id,
    'imageRef','supabase:'||p.storage_path,'isSticker',p.is_sticker,'thumbnailRef','supabase:'||p.thumbnail_path,'dominantColor',p.dominant_color,'normalizedX',p.normalized_x,'normalizedY',p.normalized_y,'x',p.x,'y',p.y,'scale',p.scale,'rotation',p.rotation,
    'updatedBy',p.updated_by,'updatedAt',p.updated_at,'revision',p.revision) order by p.created_at),'[]'::jsonb) into result
    from public.pinboard_items p where (p_paired and p.couple_id=p_scope) or (not p_paired and p.owner_id=uid and p.couple_id is null);
  return result;
end $$;


create or replace function public.annrh_delete_pin(p_id uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare p public.pinboard_items; uid uuid:=private.uid();
begin
  select * into p from public.pinboard_items where id=p_id for update;
  if p.id is null then return '{"ok":true}'::jsonb; end if;
  if p.owner_id<>uid then raise exception 'Chỉ người thêm ảnh được xóa.'; end if;
  delete from public.pinboard_items where id=p_id;
  return jsonb_build_object('ok',true,'path',p.storage_path,'thumbnailPath',p.thumbnail_path);
end $$;

create or replace function private.can_media(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and (split_part(path,'/',1)=auth.uid()::text or
    exists(select 1 from public.posts p where p.storage_path=path and private.can_couple(p.couple_id)) or
    exists(select 1 from public.pinboard_items p where
      (p.storage_path=path or p.thumbnail_path=path) and private.can_couple(p.couple_id)))
$$;

drop policy annrh_remove_unused on storage.objects;
create policy annrh_remove_unused on storage.objects for delete to authenticated
using(bucket_id='annrh-media' and (storage.foldername(name))[1]=auth.uid()::text
  and not exists(select 1 from public.posts p where p.storage_path=name)
  and not exists(select 1 from public.pinboard_items p where p.storage_path=name or p.thumbnail_path=name));

create or replace function public.annrh_move_pin(p_id uuid,p_x double precision,p_y double precision,p_scale double precision,p_rotation double precision) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid:=private.uid(); p public.pinboard_items;
begin
  select * into p from public.pinboard_items where id=p_id for update;
  if p.id is null or not (p.owner_id=uid or private.can_couple(p.couple_id)) then raise exception 'Không có quyền sửa ảnh.'; end if;
  if p.couple_id is not null and not private.can_couple(p.couple_id) then raise exception 'Kết nối đã kết thúc.'; end if;
  if abs(p_x)>1000000 or abs(p_y)>1000000 or abs(p_rotation)>100000 or p_scale not between 0.1 and 8 then raise exception 'Biến đổi không hợp lệ.'; end if;
  update public.pinboard_items set x=p_x,y=p_y,scale=p_scale,rotation=p_rotation,updated_by=uid,updated_at=clock_timestamp(),revision=revision+1 where id=p_id;
  return jsonb_build_object('ok',true,'revision',p.revision+1);
end $$;
