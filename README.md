# Gilead Eatery
Food ordering app: customers order and track; staff manage orders, menu, delivery areas and opening.

## One-time setup (free Supabase account)
1. supabase.com > New project.
2. SQL Editor > paste all of `setup.sql` > Run.
3. Authentication > Sign In / Providers > turn ON "Allow anonymous sign-ins".
4. Authentication > Users > Add user (your email and a strong password). Copy the user's ID.
5. SQL Editor: `insert into public.staff values ('PASTE-USER-ID');`
6. Settings > API: copy the Project URL and the anon/publishable key into `config.js`.
   Never use the service_role/secret key.

Then in the app: Help > Staff sign in. Add dishes and areas, and set "Accepting orders" to Yes.
