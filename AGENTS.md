# AGENTS.md

Personal home lab: ~25 independent Docker Compose stacks, one per top-level directory. No application code to build or test — all work is compose/config edits. `README.md` has the service catalog, ports, and architecture diagram. `CLAUDE.md` (repo root) is the Claude Code counterpart and agrees with this file.

Skill: `homelab-ops` (`.agents/skills/homelab-ops/`, symlinked to `.claude/skills/`) holds the SSH operations workflow — load it for any live-server task.

## Commands

- Start a service: `cd <service> && docker compose up -d`
- Validate without starting: `cd <service> && docker compose config -q`
- Validate every stack at once: `scripts/validate-compose.sh` (CI runs it too; read-only, needs no networks or real `.env`).
- External network `homelab_net` is required by postgres, nginx, nginx-proxy-manager, coolify (`external: true`) and joined by authentik. Create it on a new host: `docker network create homelab_net || true`.
- Compose filename: always `docker-compose.yaml` (`.yml` unified in 2026-08; the last `compose.yaml` files in dozzle, nginx and vaultwarden were renamed in 2026-11).
- `.env.example` exists for `airflow/`, `beszel/`, `dagster/`, `homepage/`, `kafka/`, `n8n/`, `prefect/`, `seaweedfs/`, `sonarqube/` — copy to `.env` first. Other stacks use inline env vars in the compose file.
- Postgres mounts `init-db.sh` into `/docker-entrypoint-initdb.d`; edits only take effect on first volume init, not restart.

## Live operations (ssh homelab)

- Hosts: `homelab` (`root@178.105.115.150`), fallback `homelab-ts` (Tailscale `deploy@100.92.222.34`). No compose work happens locally — everything runs on `ubuntu-lab`.
- Inspect before restarting: `docker ps -a` + `docker inspect` (mounts, `.State.Error`). A bare `docker start` on `Exited (127)` just replays the same mount failure.
- `mongodb` and `postgres-homelab` are Dockhand-managed orphans (compose projects `mongodb` / `postgres-lab-db`, stacks under `dockhand_data/.../ubuntulab/`). Editing them outside Dockhand causes drift — pick one manager per stack. `postgres/` here needs `-p postgres-lab-db` to match the live volume.
- DB ports 27017/5432 are blocked from the internet via the `DOCKER-USER` iptables chain (localhost, tailscale0, inter-container allowed; persisted with `iptables-persistent`). `docker-proxy` bypasses UFW, so removing `ports:` alone does not hide a DB — re-save rules after changes (`netfilter-persistent save`).
- Missing `_data` under `/var/lib/docker/volumes/` means data is gone; recreating it starts a fresh empty DB. Warn before doing it.
- `(unhealthy)` after long uptime is often the `runc` exec bug (`fork/exec /proc/self/fd/6`), not app failure — host reboot clears it.
- If a file bind-mount source is missing, Docker auto-creates a **directory** (seen with `postgres-lab-db/init-db.sh`) — replace with a file.

## Architecture gotchas

- **No shared network convention.** Each stack defines its own bridge network (`proxy`, `homelab`, `llm_net`, `seaweed_net`, `sonarnet`, `jenkins_network`, external `homelab_net`), and several declare none. Check the actual `networks:` block before wiring a new service to Traefik or another stack; don't silently unify.
- Traefik routing: labels live in each service's own compose file — path-prefix on `api-homelab.jeerasakananta.dev` with a stripprefix middleware (see `coolify/docker-compose.yaml`).
- Default ports overlap (8080: n8n, Open WebUI, SeaweedFS volume, dozzle localhost). Check the target compose file before running two services together.

## Conventions

- Pin image versions explicitly; never `:latest` (see `dozzle/docker-compose.yaml` comments).
- Adding a service: update `README.md` (catalog, mermaid diagram, ports table) AND `.gitignore` (data dirs / secrets) together — history shows both move with a new stack.
- Secrets and persistent data are gitignored (`.env`, `*.pem`, `*.key`, `traefik/acme.json`, `vaultwarden/vw-data`, `homeassistant/config`, `sonarqube/data/`). Never commit them.
- Commit messages follow Conventional Commits (`feat:`, `fix:`, `build(scope):`).

## Staleness

- `log-generator/` (fake-log container for log testing) and empty `harbor/`, `data/` exist but are not documented in `README.md` or `CLAUDE.md`.
