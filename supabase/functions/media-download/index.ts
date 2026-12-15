// The platform supplies these secrets. No server key is shipped in Flutter.
const base = Deno.env.get('SUPABASE_URL')!;
const anon = Deno.env.get('SUPABASE_ANON_KEY')!;
const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const headers = {
  'Cache-Control': 'private, no-store, max-age=0',
  'CDN-Cache-Control': 'no-store',
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, x-client-info, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const fail = (status: number, message: string) => new Response(JSON.stringify({ message }), {
  status, headers: { ...headers, 'Content-Type': 'application/json' },
});
Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers });
  if (req.method !== 'POST') return fail(405, 'Chỉ hỗ trợ POST.');
  const authorization = req.headers.get('Authorization') ?? '';
  if (!authorization.startsWith('Bearer ')) return fail(401, 'Bạn cần đăng nhập.');
  try {
    const userHeaders = { apikey: anon, Authorization: authorization, 'Content-Type': 'application/json' };
    const { path } = await req.json();
    if (typeof path !== 'string' || path.length > 300 || !/^[a-f0-9-]+\/[a-f0-9-]+\.(jpg|jpeg|png|webp|mp4|mov)$/.test(path)) {
      return fail(400, 'Đường dẫn không hợp lệ.');
    }
    const permission = await fetch(`${base}/rest/v1/rpc/annrh_media_access`, {
      method: 'POST', headers: userHeaders, body: JSON.stringify({ p_path: path }),
    });
    // PostgREST verifies the JWT; the RPC also requires an authenticated UID.
    // No extra Auth round trip is needed before the same permission check.
    if (permission.status === 401) return fail(401, 'Phiên đăng nhập hết hạn.');
    if (!permission.ok || (await permission.json()) !== true) return fail(403, 'Bạn không còn quyền xem ảnh/video này.');
    const file = await fetch(`${base}/storage/v1/object/authenticated/annrh-media/${path}`, {
      headers: { apikey: service, Authorization: `Bearer ${service}` },
    });
    if (!file.ok) return fail(404, 'File không còn tồn tại.');
    return new Response(file.body, { headers: { ...headers,
      // functions_client decodes this as bytes, for both images and videos.
      'Content-Type': 'application/octet-stream',
    } });
  } catch {
    return fail(500, 'Không thể tải ảnh/video. Hãy thử lại.');
  }
});
