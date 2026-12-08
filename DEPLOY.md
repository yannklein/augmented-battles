# Deploying to Coolify

The app ships as a Docker image built from the `Dockerfile` at the repo root.
It needs PostgreSQL and Redis (Redis carries the ActionCable game updates).

## 1. Create the databases

In the Coolify project, add two resources:

- **PostgreSQL** (Coolify's default, 18, is tested and works). Copy its *internal* connection URL.
- **Redis**. Copy its *internal* connection URL.

## 2. Create the app

- **New resource → Public/Private repository** → this repo, branch `main`.
- **Build pack:** `Dockerfile` (not Nixpacks).
- **Port:** `3000`.
- **Domain:** e.g. `https://battles.example.com`. HTTPS is required: browsers
  only give camera access (AR mode) on secure pages.
- **Health check path:** `/up`.

## 3. Environment variables

| Variable           | Value                                             |
|--------------------|---------------------------------------------------|
| `DATABASE_URL`     | internal Postgres URL from step 1                 |
| `REDIS_URL`        | internal Redis URL from step 1                    |
| `RAILS_MASTER_KEY` | contents of `config/master.key` (never commit it) |
| `APP_HOST`         | the domain without `https://`, used in emails     |

## 4. Deploy

On start, the container runs `rails db:prepare`: it creates the database on the
first boot, then only runs pending migrations.

## Notes

- On a brand-new database, `db:prepare` also runs `db/seeds.rb`, which creates
  demo users with the password `password`. Change or delete them after the first
  deploy if the app is public.
- The image uses Ruby 3.1.2 on Debian bullseye (end-of-life, packages come from
  archive.debian.org). Moving to a newer Ruby would allow a supported base image.
- Test the image locally with `docker build --platform linux/amd64 -t augmented-battles .`
