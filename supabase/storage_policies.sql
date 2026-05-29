-- Run in Supabase Dashboard → SQL Editor (bucket: yepster-media, public).
-- Requires: Authentication → Third-Party Auth → Firebase (yepster-6dd70).
-- Path in app: avatars/{firebaseUid}/profile.jpg

DROP POLICY IF EXISTS "Public read yepster-media" ON storage.objects;
DROP POLICY IF EXISTS "Users upload own avatar" ON storage.objects;
DROP POLICY IF EXISTS "Users update own avatar" ON storage.objects;
DROP POLICY IF EXISTS "Users delete own avatar" ON storage.objects;
DROP POLICY IF EXISTS "Firebase users upload own avatar" ON storage.objects;
DROP POLICY IF EXISTS "Firebase users update own avatar" ON storage.objects;
DROP POLICY IF EXISTS "Firebase users delete own avatar" ON storage.objects;

CREATE POLICY "Public read yepster-media"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'yepster-media');

-- Firebase JWT: use `sub` claim (Firebase uid). Works with role `anon` (no Blaze / no custom claims).
CREATE POLICY "Firebase users upload own avatar"
ON storage.objects FOR INSERT
TO anon, authenticated
WITH CHECK (
  bucket_id = 'yepster-media'
  AND split_part(name, '/', 1) = 'avatars'
  AND split_part(name, '/', 2) = (auth.jwt() ->> 'sub')
  AND split_part(name, '/', 3) = 'profile.jpg'
);

CREATE POLICY "Firebase users update own avatar"
ON storage.objects FOR UPDATE
TO anon, authenticated
USING (
  bucket_id = 'yepster-media'
  AND split_part(name, '/', 1) = 'avatars'
  AND split_part(name, '/', 2) = (auth.jwt() ->> 'sub')
)
WITH CHECK (
  bucket_id = 'yepster-media'
  AND split_part(name, '/', 1) = 'avatars'
  AND split_part(name, '/', 2) = (auth.jwt() ->> 'sub')
  AND split_part(name, '/', 3) = 'profile.jpg'
);

CREATE POLICY "Firebase users delete own avatar"
ON storage.objects FOR DELETE
TO anon, authenticated
USING (
  bucket_id = 'yepster-media'
  AND split_part(name, '/', 1) = 'avatars'
  AND split_part(name, '/', 2) = (auth.jwt() ->> 'sub')
);
