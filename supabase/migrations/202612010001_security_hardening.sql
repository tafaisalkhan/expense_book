insert into storage.buckets (id, name, public, file_size_limit)
values ('user-backups', 'user-backups', false, 629145600)
on conflict (id) do update
set public = false, file_size_limit = 629145600;

create table if not exists public.user_subscriptions (
  firebase_uid text primary key,
  product_id text not null,
  purchase_token text not null,
  status text not null default 'active',
  expires_at timestamptz not null,
  updated_at timestamptz not null default now()
);
alter table public.user_subscriptions enable row level security;
drop policy if exists "Deny all direct access to user_subscriptions"
  on public.user_subscriptions;
create policy "Deny all direct access to user_subscriptions"
  on public.user_subscriptions for all using (false) with check (false);

create table if not exists public.user_backup_metadata (
  firebase_uid text primary key,
  storage_path text not null,
  exported_at timestamptz not null,
  size_bytes bigint not null default 0,
  expense_count integer not null default 0,
  updated_at timestamptz not null default now()
);
alter table public.user_backup_metadata enable row level security;
drop policy if exists "Deny all direct access to user_backup_metadata"
  on public.user_backup_metadata;
create policy "Deny all direct access to user_backup_metadata"
  on public.user_backup_metadata for all using (false) with check (false);

-- storage.objects is default-deny under RLS. Do not add an anon/authenticated
-- policy for user-backups; the Edge Function uses service_role and signed URLs.
