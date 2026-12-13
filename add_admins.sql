-- Admin list badalne ke liye (data delete nahi hota). Naya admin: email list mein add karein.
create or replace function is_admin() returns boolean language sql stable security definer set search_path = public as $$
  select lower(coalesce(auth.jwt() ->> 'email', '')) in ('syedabdullah216@gmail.com', 'zulqarnainbhatti056@gmail.com') $$;
