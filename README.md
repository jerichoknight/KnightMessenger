# Sipher Connect

Elegant, modern work chat starter built with Next.js (App Router), TypeScript, Tailwind CSS, and Supabase (auth, database, realtime).

## Features

- Auth: email/password sign up and login via Supabase Auth
- Profiles, Groups, Group Memberships, Messages schema with RLS
- Protected landing page and basic session handling
- Realtime-ready schema for group chat (UI intentionally omitted per request)

## Getting Started

1) Create a Supabase project
- Go to `https://supabase.com` and create a free project.
- In Settings → API, copy the `Project URL` and the `anon` public key.

2) Configure environment variables

Create `.env.local` (or copy `.env.local.example`) with:

```
NEXT_PUBLIC_SUPABASE_URL=your-project-url
NEXT_PUBLIC_SUPABASE_ANON_KEY=your-anon-key
```

3) Apply the database schema

- Open the Supabase SQL editor and paste `supabase/schema.sql`. Run it.
- This creates `profiles`, `groups`, `group_members`, and `messages` with safe RLS.

4) Install and run

```
npm install
npm run dev
```

Visit `http://localhost:3000`. Use Sign up to create your first user.

## Realtime

Enable Realtime on the `messages` table in Supabase (Database → Replication → Realtime) to stream inserts. You can subscribe in the client with `supabase.channel(...).on('postgres_changes', ...)`.

## Recommended Database

**Supabase**: Postgres with built-in Auth, Storage, and Realtime. Free tier is generous and perfect for early-stage apps. You keep full SQL and RLS control without design limitations.

## Hosting Recommendation

**Vercel** is the best fit: fast, very affordable/free for hobby, no design constraints, automatic previews, edge functions support, and first-class Next.js integration. Alternatives: **Fly.io** or **Render** also offer low-cost containers if you prefer a non-Next hosting platform.

### Deploy to Vercel

1. Push this repo to GitHub/GitLab.
2. Import the project in Vercel.
3. Add the two env vars from above in Vercel Project Settings.
4. Deploy. Your app will be live in minutes.

## Next steps

- Build the chat UI (group list, create group, add users, message view)
- Add message subscriptions via Supabase Realtime
- Add file uploads (Supabase Storage) for attachments and avatars
- Add invitation links and role management


