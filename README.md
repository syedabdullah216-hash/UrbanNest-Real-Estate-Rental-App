# EstateFlow — Property Rental Management Starter

A responsive property rental website starter with a customer portal, admin workspace, landlord listing submissions, property visit requests, PKR pricing, and light/dark themes.

## Included
- A reference-inspired long-form landing page with a premium residential catalog layout
- 50 starter/sample residences across Lahore, Islamabad and Karachi (seeded by `supabase.sql`)
- City, area, property type, bedroom and rent filters, plus category tabs and show-more pagination
- `index.html` — website, sign-in/register dialogs, request dialogs, dashboards
- `styles.css` — responsive styling and dark/light theme variables
- `app.js` — Supabase authentication and database integration
- `supabase.sql` — database tables, signup trigger, and Row Level Security policies

## 1. Create your Supabase project
1. Create a project at https://supabase.com.
2. Open **Project Settings → API**.
3. Copy the Project URL and the `anon` / publishable key.
4. In `app.js`, replace:
   - `YOUR_SUPABASE_PROJECT_URL`
   - `YOUR_SUPABASE_ANON_KEY`

Never put a Supabase `service_role` key in frontend code.

## 2. Create the database
1. In Supabase, open **SQL Editor → New query**.
2. Paste the full contents of `supabase.sql` and run it.
3. In **Authentication → URL Configuration**, set your live website URL and local development URL as allowed redirect URLs.
4. For testing, you may turn email confirmation off in Authentication settings. For a live site, configure email confirmation and SMTP.

## 3. Create the first admin
1. Register your own account from the website.
2. In Supabase, open **Authentication → Users**, find your user and copy its UUID.
3. Run this query in SQL Editor, replacing the UUID:

```sql
update public.profiles
set role = 'admin'
where id = 'YOUR-USER-UUID';
```

The public registration form only creates customer accounts. Admin privileges must be assigned securely from Supabase.

## 4. Run locally
You can open `index.html` directly for the visual preview. For a local web server, use VS Code Live Server or run:

```bash
python -m http.server 8000
```

Then visit http://localhost:8000.

## 5. Deploy with GitHub Pages
1. Create a GitHub repository.
2. Upload all four project files (keep them in the repository root).
3. In GitHub, open **Settings → Pages** and deploy from your main branch / root folder.
4. Add the published GitHub Pages URL to Supabase's allowed redirect URLs.

## Property catalogue
The SQL setup seeds 50 starter residences across Lahore, Islamabad and Karachi. These are demo listings with illustrative imagery and sample rents; replace or edit them with verified owner listings before public launch. The website also includes a local preview fallback so the catalogue is visible before Supabase is configured.

## Main workflows
- Customers register/sign in before requesting a property visit or submitting a landlord listing.
- Landlord listing submissions are saved as `pending` and appear in the admin workspace.
- Admin approves or rejects listing requests. Approved requests are published to `properties` and become visible in the customer catalog.
- Customers can see their own visit and listing requests. Admins can review all requests.
- Theme choice is stored in the browser's local storage.

## Notes before production
- This is a front-end starter, not a fully audited production system.
- Property images currently use a cover-image URL. Add Supabase Storage buckets and upload UI if you want direct photo uploads.
- Add server-side notifications/email, rate limiting, stronger validation, and an admin-only workflow for rescheduling visits before production.
- Supabase RLS is enabled. Test policies with separate customer and admin accounts before launch.
- The admin dashboard relies on the `profiles.role = 'admin'` value. Do not expose or use a service-role key in browser code.
