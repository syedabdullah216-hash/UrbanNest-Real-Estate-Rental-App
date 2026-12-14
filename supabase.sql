-- EstateFlow Supabase schema. Run this in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  email text,
  role text not null default 'customer' check (role in ('customer','admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.listing_requests (
  id uuid primary key default gen_random_uuid(),
  landlord_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  property_type text not null,
  location text not null,
  price numeric(14,2) not null check (price >= 0),
  price_period text not null default 'month' check (price_period in ('day','week','month')),
  rental_durations text[] not null default array['monthly'],
  bedrooms integer not null default 0,
  bathrooms integer not null default 0,
  cover_image text,
  description text,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.properties (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references public.profiles(id) on delete set null,
  title text not null,
  property_type text not null,
  location text not null,
  price numeric(14,2) not null check (price >= 0),
  price_period text not null default 'month' check (price_period in ('day','week','month')),
  rental_durations text[] not null default array['monthly'],
  bedrooms integer not null default 0,
  bathrooms integer not null default 0,
  cover_image text,
  description text,
  status text not null default 'approved' check (status in ('pending','approved','rejected','unavailable')),
  created_at timestamptz not null default now()
);

create table if not exists public.visit_requests (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties(id) on delete cascade,
  customer_id uuid not null references public.profiles(id) on delete cascade,
  full_name text not null,
  phone text not null,
  visit_date date not null,
  visit_time time not null,
  message text,
  status text not null default 'pending' check (status in ('pending','approved','rejected','rescheduled','completed')),
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

-- Create a customer profile automatically after signup.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name, email, role)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name','New customer'), new.email, 'customer')
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

alter table public.profiles enable row level security;
alter table public.listing_requests enable row level security;
alter table public.properties enable row level security;
alter table public.visit_requests enable row level security;
alter table public.notifications enable row level security;

-- Profiles: users can read/update their own profile; admins can read all.
drop policy if exists "profiles read own or admin" on public.profiles;
create policy "profiles read own or admin" on public.profiles for select using (id = auth.uid() or public.is_admin());
drop policy if exists "profiles update own" on public.profiles;
create policy "profiles update own" on public.profiles for update using (id = auth.uid()) with check (id = auth.uid() and role = 'customer');

-- Listings: owners create/read their own; admins manage all.
drop policy if exists "landlords create own listing requests" on public.listing_requests;
create policy "landlords create own listing requests" on public.listing_requests for insert with check (landlord_id = auth.uid());
drop policy if exists "owners and admins read listing requests" on public.listing_requests;
create policy "owners and admins read listing requests" on public.listing_requests for select using (landlord_id = auth.uid() or public.is_admin());
drop policy if exists "admins update listing requests" on public.listing_requests;
create policy "admins update listing requests" on public.listing_requests for update using (public.is_admin()) with check (public.is_admin());

-- Public catalog: approved properties visible to everyone; admins manage; owners can see their own.
drop policy if exists "approved properties public read" on public.properties;
create policy "approved properties public read" on public.properties for select using (status = 'approved' or owner_id = auth.uid() or public.is_admin());
drop policy if exists "admins insert properties" on public.properties;
create policy "admins insert properties" on public.properties for insert with check (public.is_admin());
drop policy if exists "admins update properties" on public.properties;
create policy "admins update properties" on public.properties for update using (public.is_admin()) with check (public.is_admin());
drop policy if exists "admins delete properties" on public.properties;
create policy "admins delete properties" on public.properties for delete using (public.is_admin());

-- Visit requests: customers create/read their own; admins manage all.
drop policy if exists "customers create own visits" on public.visit_requests;
create policy "customers create own visits" on public.visit_requests for insert with check (customer_id = auth.uid());
drop policy if exists "customers and admins read visits" on public.visit_requests;
create policy "customers and admins read visits" on public.visit_requests for select using (customer_id = auth.uid() or public.is_admin());
drop policy if exists "admins update visits" on public.visit_requests;
create policy "admins update visits" on public.visit_requests for update using (public.is_admin()) with check (public.is_admin());

-- Notifications: each user reads and updates their own notifications; admins can create.
drop policy if exists "users read own notifications" on public.notifications;
create policy "users read own notifications" on public.notifications for select using (user_id = auth.uid() or public.is_admin());
drop policy if exists "admins create notifications" on public.notifications;
create policy "admins create notifications" on public.notifications for insert with check (public.is_admin());
drop policy if exists "users update own notifications" on public.notifications;
create policy "users update own notifications" on public.notifications for update using (user_id = auth.uid()) with check (user_id = auth.uid());

-- IMPORTANT: After creating your first account, promote your own user to admin
-- from Supabase SQL Editor (replace with your auth user's UUID):
-- update public.profiles set role = 'admin' where id = 'YOUR-USER-UUID';


-- 50 sample residences for the initial catalogue. Safe to re-run: matching title/location pairs are skipped.
insert into public.properties (title, property_type, location, price, price_period, rental_durations, bedrooms, bathrooms, cover_image, description, status)
select seed.title, seed.property_type, seed.location, seed.price, seed.price_period, seed.rental_durations, seed.bedrooms, seed.bathrooms, seed.cover_image, seed.description, seed.status
from (values
  ('The Orchard Residence', 'House', 'DHA Phase 5, Lahore', 185000, 'month', array['monthly','weekly','daily']::text[], 4, 4, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Parkview Family Home', 'House', 'Bahria Town, Lahore', 145000, 'month', array['monthly','weekly','daily']::text[], 4, 3, 'https://images.unsplash.com/photo-1600566753086-00f18fb6b3ea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('The Gulberg Apartment', 'Apartment', 'Gulberg III, Lahore', 95000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600210492486-724fe5c67fb0?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Canal View Portion', 'Portion', 'Johar Town, Lahore', 65000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Contemporary Villa', 'House', 'DHA Phase 6, Lahore', 260000, 'month', array['monthly','weekly','daily']::text[], 5, 5, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('The F-11 Residence', 'House', 'F-11 Markaz, Islamabad', 210000, 'month', array['monthly','weekly','daily']::text[], 4, 4, 'https://images.unsplash.com/photo-1600607687644-c7171b42498f?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Margalla View Apartment', 'Apartment', 'E-11, Islamabad', 88000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Capital Heights', 'Apartment', 'G-11, Islamabad', 115000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600566752355-35792bedcfea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('The Diplomatic Enclave Home', 'House', 'Diplomatic Enclave, Islamabad', 320000, 'month', array['monthly','weekly','daily']::text[], 5, 5, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Bahria Enclave Living', 'Portion', 'Bahria Enclave, Islamabad', 72000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Clifton Seaview Residence', 'Apartment', 'Clifton Block 5, Karachi', 155000, 'month', array['monthly','weekly','daily']::text[], 3, 3, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('The Creek House', 'House', 'DHA Phase 8, Karachi', 295000, 'month', array['monthly','weekly','daily']::text[], 5, 5, 'https://images.unsplash.com/photo-1600566753086-00f18fb6b3ea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Bahadurabad Apartment', 'Apartment', 'Bahadurabad, Karachi', 78000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600210492486-724fe5c67fb0?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('KDA Modern Portion', 'Portion', 'North Nazimabad, Karachi', 58000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('The Zamzama Residence', 'Apartment', 'Zamzama, Karachi', 185000, 'month', array['monthly','weekly','daily']::text[], 3, 3, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Model Town Classic', 'House', 'Model Town, Lahore', 175000, 'month', array['monthly','weekly','daily']::text[], 4, 4, 'https://images.unsplash.com/photo-1600607687644-c7171b42498f?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Askari Garden Flat', 'Apartment', 'Askari 11, Lahore', 72000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Lake City Retreat', 'House', 'Lake City, Lahore', 225000, 'month', array['monthly','weekly','daily']::text[], 5, 4, 'https://images.unsplash.com/photo-1600566752355-35792bedcfea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Wapda Town Family Portion', 'Portion', 'Wapda Town, Lahore', 62000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('DHA Raya Villa', 'House', 'DHA Phase 6, Lahore', 310000, 'month', array['monthly','weekly','daily']::text[], 5, 6, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('B-17 Skyline Apartment', 'Apartment', 'B-17 Multi Gardens, Islamabad', 68000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('F-10 Executive Home', 'House', 'F-10, Islamabad', 275000, 'month', array['monthly','weekly','daily']::text[], 5, 4, 'https://images.unsplash.com/photo-1600566753086-00f18fb6b3ea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('I-8 Markaz Residence', 'Apartment', 'I-8 Markaz, Islamabad', 105000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600210492486-724fe5c67fb0?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Gulberg Greens Villa', 'House', 'Gulberg Greens, Islamabad', 240000, 'month', array['monthly','weekly','daily']::text[], 4, 4, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('PWD Family Portion', 'Portion', 'PWD Housing, Islamabad', 55000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('DHA Phase 6 Apartment', 'Apartment', 'DHA Phase 6, Karachi', 120000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600607687644-c7171b42498f?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('PECHS Garden Home', 'House', 'PECHS Block 2, Karachi', 195000, 'month', array['monthly','weekly','daily']::text[], 4, 3, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Gulshan Comfort Flat', 'Apartment', 'Gulshan-e-Iqbal, Karachi', 62000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600566752355-35792bedcfea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Shaheed-e-Millat Portion', 'Portion', 'Shaheed-e-Millat, Karachi', 85000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Bath Island Residence', 'Apartment', 'Bath Island, Karachi', 175000, 'month', array['monthly','weekly','daily']::text[], 3, 3, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Garden Town Residence', 'House', 'Garden Town, Lahore', 135000, 'month', array['monthly','weekly','daily']::text[], 3, 3, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Valencia Family Home', 'House', 'Valencia Town, Lahore', 165000, 'month', array['monthly','weekly','daily']::text[], 4, 3, 'https://images.unsplash.com/photo-1600566753086-00f18fb6b3ea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('State Life Apartment', 'Apartment', 'State Life, Lahore', 58000, 'month', array['monthly','weekly','daily']::text[], 2, 1, 'https://images.unsplash.com/photo-1600210492486-724fe5c67fb0?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('DHA Phase 4 Portion', 'Portion', 'DHA Phase 4, Lahore', 78000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Raiwind Road Villa', 'House', 'Raiwind Road, Lahore', 195000, 'month', array['monthly','weekly','daily']::text[], 5, 4, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('E-7 Margalla House', 'House', 'E-7, Islamabad', 420000, 'month', array['monthly','weekly','daily']::text[], 6, 6, 'https://images.unsplash.com/photo-1600607687644-c7171b42498f?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('F-6 Boutique Apartment', 'Apartment', 'F-6, Islamabad', 165000, 'month', array['monthly','weekly','daily']::text[], 3, 3, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('G-13 Family Portion', 'Portion', 'G-13, Islamabad', 65000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600566752355-35792bedcfea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Soan Garden Residence', 'House', 'Soan Garden, Islamabad', 125000, 'month', array['monthly','weekly','daily']::text[], 4, 3, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('DHA Phase 2 Islamabad Flat', 'Apartment', 'DHA Phase 2, Islamabad', 92000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Navy Housing Apartment', 'Apartment', 'Navy Housing Scheme, Karachi', 72000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('DHA Phase 5 Karachi Home', 'House', 'DHA Phase 5, Karachi', 250000, 'month', array['monthly','weekly','daily']::text[], 4, 4, 'https://images.unsplash.com/photo-1600566753086-00f18fb6b3ea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Federal B Area Portion', 'Portion', 'Federal B Area, Karachi', 52000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600210492486-724fe5c67fb0?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Scheme 33 Apartment', 'Apartment', 'Scheme 33, Karachi', 48000, 'month', array['monthly','weekly','daily']::text[], 2, 1, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Khayaban-e-Bukhari Residence', 'House', 'DHA Phase 6, Karachi', 285000, 'month', array['monthly','weekly','daily']::text[], 5, 5, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Bahria Orchard Villa', 'House', 'Bahria Orchard, Lahore', 118000, 'month', array['monthly','weekly','daily']::text[], 3, 3, 'https://images.unsplash.com/photo-1600607687644-c7171b42498f?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Paragon City Apartment', 'Apartment', 'Paragon City, Lahore', 68000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Faisal Town Portion', 'Portion', 'Faisal Town, Lahore', 59000, 'month', array['monthly','weekly','daily']::text[], 2, 2, 'https://images.unsplash.com/photo-1600566752355-35792bedcfea?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('F-8 Central Residence', 'Apartment', 'F-8, Islamabad', 135000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved'),
  ('Clifton Block 2 Apartment', 'Apartment', 'Clifton Block 2, Karachi', 142000, 'month', array['monthly','weekly','daily']::text[], 3, 2, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?auto=format&fit=crop&w=1000&q=82', 'A thoughtfully presented rental residence with clear details and private viewing available.', 'approved')
) as seed(title, property_type, location, price, price_period, rental_durations, bedrooms, bathrooms, cover_image, description, status)
where not exists (select 1 from public.properties p where p.title = seed.title and p.location = seed.location);
