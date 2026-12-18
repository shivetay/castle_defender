# Verifier Docker (#284 / #301)

Godot **4.7.2** headless + Python **claim/submit** wrapper (`psycopg`) for the PvP
verification worker.

- Same editor binary / SHA-512 as `.github/scripts/install_godot.sh`
- Non-root user `verifier` (uid 10001)
- Packs under `/app/packs` (bind-mount; `.dockerignore` keeps them out of the image)
- Writable only `/tmp/verifier` (compose uses `read_only` + tmpfs)
- Wrapper: `worker.py` → `private.claim_verification` / `private.submit_verification`

SQL queue and functions: migration `supabase/migrations/*_attack_verification.sql` (#304).
`verify_main.gd` is in the repo (#303); the `verify_*.pck` pack comes from the export preset
„Verifier” (#305, `packs/README.md`). Until the migration is applied to the project (owner's
approval) and a pack is on the host, use `smoke` on the VPS.

## SQL contract (#304)

| Call | Returns |
| --- | --- |
| `select private.claim_verification(:worker_id)` | one job (`jsonb`, shape of `attack_replay` + `attack_id`, `sim_version`) or `null` when the queue is empty |
| `select private.submit_verification(:attack_id::uuid, :result::jsonb)` | `verified`, `mismatch` or `rejected` (bad shape: job stays queued with `last_error = 'bad_result'`) |

- `worker_id`: `[A-Za-z0-9_.-]{1,64}` (`WORKER_ID`), otherwise `bad_worker`.
- Lease 5 min, max 3 attempts; after that the attack is `failed` (no loot, target unlocked).
- `submit_verification` raises `lease_expired` (no valid lease) or `not_pending` (attack already has a
  result); the wrapper rolls back and the lease runs out.
- A job is claimable once the phone's ruins arrive (`record_destroyed`) or 15 s after `finish_attack`.
- Bot attacks (#413, ADR 0016): the job has `bot_idx` (null for PvP) and an empty `castle`; the pack builds
  the bot castle from `BotRoster` and rejects a `map_seed` that is not `BotRoster.seed_of(bot_idx)`
  (`bad_bot_seed`). The queue hands out PvP jobs first, then bot jobs, FIFO within each group.
  Bot jobs are claimable at once (no ruins to wait for).
- Mode `private.settings.bot_verification_mode` for bot attacks, separate from PvP: `shadow` (default)
  or `enforce` (loot, PvE points and campaign progress only from the worker result). Before `enforce`
  raise `min_code` (ADR 0006) so old clients without a server-approved plan stop attacking, and ship
  the client side of #417 (`verifying` status).
- Mode `private.settings.verification_mode`: `shadow` (default; worker only compares) or `enforce`
  (loot, rating, shield and ruins only from the worker result; needs Edge/client §6 first).

## Role `verifier` (owner, on the Supabase project — never in git/PR/logs)

The migration creates `verifier` as `NOLOGIN` with only `USAGE` on `private` and `EXECUTE` on the two
functions above. To let the worker log in (SQL editor, as `postgres`):

```sql
alter role verifier login password '<generated, stored only in server/verifier/.env on the VPS>';
```

Connection string: Supabase pooler with user `verifier.<project-ref>` → `VERIFIER_DATABASE_URL`.
Rotate: run the same `alter role` with a new password and update `.env`.

## Test environment on the VPS (ADR 0124)

A second worker for the **test** Supabase project (`zghohibhwpkqmfdiqizq`), started on demand and
stopped by a systemd timer. Production (`/root/castle_defender`, compose project `verifier`) is not
touched: the test uses its own checkout, compose project `verifier-test`
(`docker-compose.test.yml`), image `castle-defender-verifier-test:4.7.2` and `WORKER_ID=vps-test`.

Limits: 1 vCPU, `cpu_shares` 256, 1.5 GB RAM without swap, 256 processes. No restart policy and no
systemd unit: after a crash or a VPS reboot the test stays down.

One-time setup (as root, from the production checkout on `main`):

```bash
ln -sf /root/castle_defender/server/verifier/test-env.sh /usr/local/bin/test-env
test-env init          # clones /root/castle_defender_test, creates server/verifier/.env (chmod 600)
```

Then in `/root/castle_defender_test/server/verifier/.env` set `VERIFIER_DATABASE_URL` to the session
pooler of the **test** project (host `aws-1-eu-west-1.pooler.supabase.com`, not the production `aws-0-…`),
user `verifier.zghohibhwpkqmfdiqizq`, with a password generated only
for that project (`alter role verifier login password '…'` in the test project's SQL editor). Never
reuse the production password. `test-env` refuses to start when the URL contains the production ref.
Copy `verify_<n>.pck` and `.sha256` into `/root/castle_defender_test/server/verifier/packs/` and set
`SIM_VERSION`.

Daily use:

```bash
test-env up                       # main, stops after 2 h
test-env up 4h --branch feat/x    # any branch, 1 min to 8 h; `up` again resets the timer
test-env status                   # commit, container, stop time
test-env logs                     # last 50 lines; `test-env logs -f` to follow
test-env down                     # stop now
```

The test project's queue, `private.sim_versions` and modes (`verification_mode`) are separate from
production; set them in the test project's SQL editor. Configuration tables are copied from
production by `tools/copy_test_config.py` (no player data).

## Deploy from GitHub Actions (ADR 0191)

Workflow „Wdrożenie weryfikatora” (`deploy-verifier.yml`, manual, target `test` or `production`) calls `deploy.sh`
on the VPS over SSH, then adds the version to `private.sim_versions`. `deploy.sh` runs `verify-pack` on the new pack
before it replaces anything; if a check fails before the restart, the running worker is left alone.

One-time setup (owner). Two keys, one per GitHub environment; each can only run `deploy.sh` with its own target.

1. On the VPS, as root, after this code is on `main`:

   ```bash
   git -C /root/castle_defender pull --ff-only origin main
   echo >> /root/.ssh/authorized_keys   # in case the last line has no newline
   for target in test production; do
     ssh-keygen -q -t ed25519 -N '' -C "github-$target" -f "/root/deploy_key_$target"
     echo "restrict,command=\"/root/castle_defender/server/verifier/deploy.sh $target\" $(cat /root/deploy_key_$target.pub)" \
       >> /root/.ssh/authorized_keys
   done
   ```

2. GitHub → Settings → Environments → `test` and `production`, secrets in **each** environment (not repository secrets):
   - `VPS_HOST`: address of the VPS;
   - `VPS_HOST_KEY`: first two fields of `/etc/ssh/ssh_host_ed25519_key.pub` (`ssh-ed25519 AAAA…`);
   - `VPS_DEPLOY_KEY`: whole content of `/root/deploy_key_<target>`, the private key of that target.
   `SUPABASE_DB_PASSWORD` is already there (`deploy-supabase.yml`).
3. Delete the private keys from the VPS: `rm /root/deploy_key_*`.

Revoke: delete the `github-<target>` line from `/root/.ssh/authorized_keys`.

By hand as root: `deploy.sh production 0.24.0`, or `deploy.sh test 0.24.0 <sha256> < verify_2400.pck`
(the `sim_versions` row is then yours to add). Logs never go to the public Actions log; read them on the VPS.
Tests: `tools/test_verifier_deploy.py`.

## Image tag

`castle-defender-verifier:4.7.2`

## Build (on VPS / Linux with Docker)

```bash
docker build -t castle-defender-verifier:4.7.2 -f server/verifier/Dockerfile server/verifier
# or: cd server/verifier && docker compose build
```

## Run smoke (no secrets)

```bash
docker run --rm castle-defender-verifier:4.7.2 smoke
# → Godot 4.7.2.*, psycopg version, listing /app/packs
```

## Worker loop (needs host `.env`)

The container mode comes from `VERIFIER_COMMAND` in the host `.env` (`smoke` by default,
`worker`, `verify-pack`), so `docker-compose.yml` stays as in git and `git pull` never conflicts.

```bash
cd server/verifier
cp env.example .env
chmod 600 .env
# set VERIFIER_DATABASE_URL = Supabase session pooler, role verifier (not service_role)
# set VERIFIER_COMMAND=worker, then:
docker compose up --build -d
```

One-shot (exit 1 if queue empty):

```bash
docker compose run --rm verifier worker --once
```

Idle poll: 2 s. Godot timeout: 120 s. Logs: `attack_id`, elapsed ms, status / error
**class name** only — no job JSON, no player data, no connection string.

## Cutover on the VPS (#306)

Order of the owner's steps. Each step is reversible; none opens an inbound port.

1. **Role** (Supabase SQL editor, project `castle_defender`, as `postgres`): `alter role verifier
   login password '…'` (section above). Generate the password on the VPS, e.g.
   `openssl rand -base64 32`, and paste it only into the SQL editor and `.env`.
2. **`.env`** in `server/verifier/` on the VPS from `env.example`, `chmod 600 .env`:
   - `VERIFIER_DATABASE_URL`: Dashboard → Connect → *Session pooler* (IPv4, port 5432), user
     `verifier.<project-ref>`, password from step 1. Not the direct `db.<ref>.supabase.co` host
     (IPv6 only) and never a `service_role` key.
   - `SIM_VERSION`: code of the deployed client version (`python3 tools/version.py current` → `0.5.1` = `501`; the pack file name shows it too).
   - `VERIFIER_COMMAND=smoke` for now.
3. **Code**: `git pull` on `main`.
4. **Pack**: GitHub → Actions → „Wydanie” → *Run workflow* on `main` (no tag needed). From the run,
   download artifact `verify_<n>.pck` (pack + `.sha256`), copy both to `server/verifier/packs/`, then
   `cd packs && sha256sum -c verify_<n>.pck.sha256`.
5. **Image and smoke**:
   ```bash
   docker compose build                                  # castle-defender-verifier:4.7.2
   docker compose run --rm verifier smoke                # Godot 4.7.2, psycopg, pack listed
   docker compose run --rm verifier verify-pack          # exit 0, prints sim_version=<n>
   ```
6. **Database login once**: `docker compose run --rm verifier worker --once` → exit 1 and an
   idle log on an empty queue is correct; `db connect failed` means URL or password (the log shows
   the host only).
7. **Switch**: `VERIFIER_COMMAND=worker` in `.env`, `docker compose up -d`, then
   `docker compose logs -f verifier`: `worker start id=vps-1 …`, no URL, no job JSON.
8. **Check**: `docker compose ps` shows no published ports.

Rollback: `docker compose stop verifier` (the queue keeps its jobs; a lease runs out after 5 min
and the job is claimable again), then set `VERIFIER_COMMAND=smoke` in `.env` so a later `up -d`
does not start the worker again. Check the image with `docker compose run --rm verifier smoke`.
To cut database access entirely: `alter role verifier nologin`.

Restart policy is `on-failure`: a worker that crashes (exit ≠ 0) comes back, `smoke` exits 0 and
stays down. Docker does not start such a container after a VPS reboot, so `docker compose up -d`
on boot comes from systemd (`castle-defender-verifier.service`, once, as root):

```bash
cp castle-defender-verifier.service /etc/systemd/system/
# set WorkingDirectory in the unit to this directory on the VPS
systemctl daemon-reload
systemctl enable --now castle-defender-verifier
```

Rollback with the unit installed: `systemctl stop castle-defender-verifier` (runs
`docker compose stop verifier`), then `VERIFIER_COMMAND=smoke` in `.env`.

With `verification_mode = shadow` (default) the worker only compares results; loot, rating and
shields still come from `finish_attack`. Moving to `enforce` is a separate step (§7 #284).

## Packs

See `packs/README.md`. Place `verify_<sim_version>.pck` here (or mount).

```bash
docker run --rm \
  -e SIM_VERSION=501 \
  -v "$PWD/server/verifier/packs:/app/packs:ro" \
  castle-defender-verifier:4.7.2 verify-pack
```

`verify-pack` runs the pack on its own (`-- --check`) and exits 0 only when the pack reports
`sim_version=$SIM_VERSION`. Build the pack locally or take it from the release (`packs/README.md`).

## Security

- Do **not** put `VERIFIER_DATABASE_URL`, service_role keys, or player data in the image or git.
- Use host `.env` (from `env.example`) only on the VPS.
- Wrapper executes only the two `private.*` RPCs; no table grants expected for role `verifier`.
- No inbound ports; egress to Supabase pooler only.

Owner runbook: section „Cutover on the VPS (#306)” above.
