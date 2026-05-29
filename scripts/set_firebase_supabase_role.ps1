# Optional — only needed if you use Supabase policies with TO authenticated only.
# On Firebase Spark, use supabase/storage_policies.sql instead (no Blaze required).
Write-Host "Spark plan: skip this. Run supabase/storage_policies.sql in Supabase SQL Editor."
Write-Host "Blaze plan: deploy functions:onUserCreate for role=authenticated custom claim."
