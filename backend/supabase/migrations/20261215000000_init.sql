-- LoloScan cloud schema. Every table has Row Level Security; the service role
-- is used only by trusted server code (billing webhook, admin functions).
-- Administrators get NO policy that reads document contents or storage.

create extension if not exists pgcrypto;

-- ------------------------------------------------------------ profiles
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  locale text default 'ar',
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
create policy "own profile read"   on public.profiles for select using (auth.uid() = id);
create policy "own profile update" on public.profiles for update using (auth.uid() = id);

create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id) values (new.id);
  insert into public.entitlements (user_id) values (new.id);
  return new;
end $$;

-- -------------------------------------------------------- entitlements
-- Written only by the billing webhook (service role) after Play / App Store
-- receipt verification. Clients can read their own row, never write it.
create table public.entitlements (
  user_id uuid primary key references auth.users(id) on delete cascade,
  plan text not null default 'free' check (plan in ('free','premium','pro')),
  features text[] not null default '{}',
  cloud_quota_bytes bigint not null default 524288000,   -- 500 MB
  ai_monthly_credits int not null default 0,
  expires_at timestamptz,
  store text check (store in ('play','app_store')),
  original_transaction_id text,
  updated_at timestamptz not null default now()
);
alter table public.entitlements enable row level security;
create policy "own entitlement read" on public.entitlements for select using (auth.uid() = user_id);

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ------------------------------------------------------------- devices
create table public.devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  platform text not null,
  last_seen_at timestamptz not null default now(),
  revoked_at timestamptz
);
alter table public.devices enable row level security;
create policy "own devices" on public.devices for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- ------------------------------------------------------------- folders
create table public.folders (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  parent_id uuid references public.folders(id) on delete cascade,
  name text not null,
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
alter table public.folders enable row level security;
create policy "own folders" on public.folders for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- ----------------------------------------------------------- documents
-- Offline-first sync: the client's UUID is the primary key; `version`
-- implements optimistic concurrency (update ... where version = expected).
create table public.documents (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  folder_id uuid references public.folders(id) on delete set null,
  title text not null,
  kind text not null default 'scan',
  page_count int not null default 0,
  size_bytes bigint not null default 0,
  content_hash text,
  tags text[] not null default '{}',
  favorite boolean not null default false,
  version int not null default 1,
  updated_by_device uuid references public.devices(id),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index documents_user_updated on public.documents(user_id, updated_at desc);
alter table public.documents enable row level security;
create policy "own documents" on public.documents for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create table public.document_versions (
  id uuid primary key default gen_random_uuid(),
  document_id uuid not null references public.documents(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  version int not null,
  manifest jsonb not null,              -- page object paths + edit recipes
  created_at timestamptz not null default now(),
  unique (document_id, version)
);
alter table public.document_versions enable row level security;
create policy "own versions" on public.document_versions for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- ------------------------------------------------------- share links
create table public.share_links (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  document_id uuid not null references public.documents(id) on delete cascade,
  token_hash text not null unique,      -- sha256 of the random token; token itself never stored
  password_hash text,                   -- argon2id, optional
  permission text not null default 'view' check (permission in ('view','download')),
  expires_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);
alter table public.share_links enable row level security;
create policy "own links" on public.share_links for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- --------------------------------------------------------- audit log
-- Append-only; written by server code. Users can read their own trail.
create table public.audit_log (
  id bigint generated always as identity primary key,
  user_id uuid references auth.users(id) on delete set null,
  action text not null,
  target text,
  ip inet,
  created_at timestamptz not null default now()
);
alter table public.audit_log enable row level security;
create policy "own audit read" on public.audit_log for select using (auth.uid() = user_id);

-- ------------------------------------------------------- AI usage
create table public.ai_usage (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  input_tokens int not null,
  output_tokens int not null,
  model text not null,
  created_at timestamptz not null default now()
);
alter table public.ai_usage enable row level security;
create policy "own ai usage read" on public.ai_usage for select using (auth.uid() = user_id);

-- -------------------------------------------------- feature flags
create table public.feature_flags (
  key text primary key,
  enabled boolean not null default false,
  rollout_percent int not null default 100 check (rollout_percent between 0 and 100),
  min_app_version text,
  updated_at timestamptz not null default now()
);
alter table public.feature_flags enable row level security;
create policy "flags readable" on public.feature_flags for select to authenticated, anon using (true);

-- ---------------------------------------------------------- storage
-- Private bucket; objects live under <user_id>/<document_id>/<file>.
insert into storage.buckets (id, name, public) values ('documents', 'documents', false)
  on conflict (id) do nothing;

create policy "own objects read" on storage.objects for select
  using (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own objects write" on storage.objects for insert
  with check (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own objects update" on storage.objects for update
  using (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own objects delete" on storage.objects for delete
  using (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);

-- Quota check used by the client before upload and by the upload function.
create function public.storage_used_bytes() returns bigint
language sql stable security invoker as $$
  select coalesce(sum((metadata->>'size')::bigint), 0)
  from storage.objects
  where bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text;
$$;

-- Personal data export / account deletion are handled by the API
-- (/v1/account/export, /v1/account) using the service role, with audit rows.
