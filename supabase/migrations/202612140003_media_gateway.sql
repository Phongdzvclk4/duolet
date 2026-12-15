-- Private authenticated CDN responses can outlive a relationship change.
-- Never grant partners a direct Storage GET: mediate every read at the edge.
drop policy annrh_download on storage.objects;
create policy annrh_download on storage.objects for select to authenticated
using(bucket_id='annrh-media' and (storage.foldername(name))[1]=auth.uid()::text);

create function public.annrh_media_access(p_path text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  return private.can_media(p_path);
end $$;
revoke all on function public.annrh_media_access(text) from public,anon;
grant execute on function public.annrh_media_access(text) to authenticated;
