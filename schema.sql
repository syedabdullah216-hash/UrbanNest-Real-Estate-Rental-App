-- UrbanNest: Property Rental Listings (Project 17) | Supabase SQL Editor mein poora run karein
-- Run karne se pehle neeche syedabdullah216@gmail.com ko apni admin email se badal dein.

-- Pehle purane tables saaf (dobara run karne ke liye). Dhyan: in 5 tables ka purana data delete ho jata hai.
drop view if exists available_listings cascade;
drop table if exists visit_requests, properties, tenants, owners, areas cascade;
drop function if exists check_visit_date() cascade;
drop function if exists is_admin() cascade;
drop function if exists my_owner() cascade;
drop function if exists my_tenant() cascade;
drop function if exists owns_property(int) cascade;
drop function if exists sees_tenant(int) cascade;

create table areas (
  area_id serial primary key,
  city text not null,
  area_name text not null,
  unique (city, area_name)
);
create table owners (
  owner_id serial primary key,
  auth_id uuid unique default auth.uid(),
  name text not null,
  phone text not null unique,
  email text
);
create table tenants (
  tenant_id serial primary key,
  auth_id uuid unique default auth.uid(),
  name text not null,
  phone text not null unique,
  email text
);
create table properties (
  property_id serial primary key,
  owner_id int not null references owners on delete cascade,
  area_id int not null references areas,
  type text not null check (type in ('House','Flat','Portion')),
  bedrooms int not null check (bedrooms >= 0),
  size_sqft int not null check (size_sqft > 0),
  monthly_rent int not null check (monthly_rent > 0),
  status text not null default 'Available' check (status in ('Available','Rented')),
  created_at date not null default current_date
);
create table visit_requests (
  request_id serial primary key,
  property_id int not null references properties on delete cascade,
  tenant_id int not null references tenants on delete cascade,
  visit_date date not null,
  status text not null default 'Pending' check (status in ('Pending','Accepted','Declined')),
  unique (property_id, tenant_id, visit_date)  -- same property, same date dobara nahi
);

-- Business rule: visit_date past mein nahi ho sakti
create function check_visit_date() returns trigger language plpgsql as $$
begin
  if new.visit_date < current_date then raise exception 'visit_date cannot be in the past'; end if;
  return new;
end $$;
create trigger trg_visit_date before insert on visit_requests
  for each row execute function check_visit_date();

-- Index (area, status, rent) + view: rented properties search se hide
create index idx_search on properties (area_id, status, monthly_rent);
create view available_listings as
  select p.*, a.city, a.area_name from properties p join areas a using (area_id)
  where p.status = 'Available';

-- Security (RLS). Helper functions (security definer) taake policies ek doosre ko loop mein na bulayein
create function is_admin() returns boolean language sql stable security definer set search_path = public as $$
  select lower(coalesce(auth.jwt() ->> 'email', '')) in ('syedabdullah216@gmail.com', 'zulqarnainbhatti056@gmail.com') $$;
create function my_owner() returns int language sql stable security definer set search_path = public as $$
  select owner_id from owners where auth_id = auth.uid() $$;
create function my_tenant() returns int language sql stable security definer set search_path = public as $$
  select tenant_id from tenants where auth_id = auth.uid() $$;
create function owns_property(pid int) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from properties where property_id = pid and owner_id = my_owner()) $$;
create function sees_tenant(tid int) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from visit_requests v join properties p using (property_id)
                 where v.tenant_id = tid and p.owner_id = my_owner()) $$;

alter table areas enable row level security;
alter table owners enable row level security;
alter table tenants enable row level security;
alter table properties enable row level security;
alter table visit_requests enable row level security;

create policy "areas read" on areas for select using (true);
create policy "areas admin" on areas for all using (is_admin()) with check (is_admin());
create policy "owner self" on owners for all
  using (auth_id = auth.uid() or is_admin()) with check (auth_id = auth.uid() or is_admin());
create policy "tenant self" on tenants for all
  using (auth_id = auth.uid() or is_admin()) with check (auth_id = auth.uid() or is_admin());
create policy "tenant seen by owner" on tenants for select using (sees_tenant(tenant_id));
create policy "prop read" on properties for select
  using (status = 'Available' or is_admin() or owner_id = my_owner());
create policy "prop owner write" on properties for all
  using (is_admin() or owner_id = my_owner()) with check (is_admin() or owner_id = my_owner());
create policy "visit tenant" on visit_requests for all
  using (is_admin() or tenant_id = my_tenant()) with check (is_admin() or tenant_id = my_tenant());
create policy "visit owner read" on visit_requests for select using (owns_property(property_id));
create policy "visit owner update" on visit_requests for update using (owns_property(property_id));

-- Seed data (12 areas, 6 owners, 56 properties, 5 tenants, 4 visit requests)
insert into areas (city, area_name) values
 ('Lahore','DHA Phase 5'),('Lahore','Gulberg III'),('Lahore','Bahria Town'),('Lahore','Johar Town'),
 ('Karachi','DHA Phase 6'),('Karachi','Clifton'),('Karachi','Gulshan-e-Iqbal'),
 ('Islamabad','F-7'),('Islamabad','E-11'),('Islamabad','Bahria Town'),
 ('Rawalpindi','Satellite Town'),('Bahawalpur','Model Town A');
insert into owners (name, phone, email) values
 ('Malik Rizwan','0300-1111111','rizwan@demo.pk'),('Ayesha Khan','0301-2222222','ayesha@demo.pk'),
 ('Chaudhry Imran','0302-3333333','imran@demo.pk'),('Sana Mirza','0303-4444444','sana@demo.pk'),
 ('Hamza Butt','0304-5555555','hamza@demo.pk'),('Farhan Qureshi','0305-6666666','farhan@demo.pk');
insert into properties (owner_id, area_id, type, bedrooms, size_sqft, monthly_rent, status)
select 1 + g % 6, 1 + g % 12, (array['House','Flat','Portion'])[1 + g % 3], 1 + g % 5,
       450 + (g * 97) % 2500, 18000 + ((g * 7919) % 160) * 1000,
       case when g % 9 = 0 then 'Rented' else 'Available' end
from generate_series(1, 56) g;
insert into tenants (name, phone, email) values
 ('Ali Raza','0310-1000001','ali@demo.pk'),('Mariam Noor','0311-1000002','mariam@demo.pk'),
 ('Usman Tariq','0312-1000003','usman@demo.pk'),('Hina Saeed','0313-1000004','hina@demo.pk'),
 ('Bilal Ahmad','0314-1000005','bilal@demo.pk');
insert into visit_requests (property_id, tenant_id, visit_date, status) values
 (1,1,current_date+2,'Pending'),(1,2,current_date+3,'Accepted'),
 (2,3,current_date+1,'Declined'),(4,1,current_date+5,'Pending');
