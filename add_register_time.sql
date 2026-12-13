-- Registration ka waqt dikhane ke liye (sirf ek baar run karein, data delete nahi hota)
alter table owners  add column if not exists created_at timestamptz not null default now();
alter table tenants add column if not exists created_at timestamptz not null default now();
