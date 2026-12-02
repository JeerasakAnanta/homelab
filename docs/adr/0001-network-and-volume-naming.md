# 0001. Network and volume naming

Status: proposed (implemented by the draft PRs for #5 and #6)

## Context
Each stack is an independent Compose project. Network names had drifted (`homelab`, `proxy`, `sonarnet`, `jenkins_network`, `*_net`, external `homelab_net`) and one named volume used an underscore (`beszel_socket`). Persistent data already lives in `/var/data/<service>` bind mounts, not named volumes.

## Decision
- **Shared network:** `homelab_net`, declared `external: true` in every stack that must reach another stack (postgres, nginx, nginx-proxy-manager, coolify, authentik, homepage, kuma). Created once per host: `docker network create homelab_net || true`.
- **Isolated networks:** `<stack>_net` (e.g. `sonar_net`, `jenkins_net`, `proxy_net`), project-scoped, nothing else attaches.
- **Volumes:** kebab-case (`beszel-socket`, `sandbox-tls`). Persistent data stays in `/var/data/<service>` bind mounts.
- **Migration:** expand–contract. Add the new name next to the old one, deploy, then remove the old. Kuma still joins the deprecated `homelab` network until nothing else attaches to it.

## Consequences
- `scripts/validate-compose.sh` (CI) checks every stack with `docker compose config -q` and needs no networks to exist.
- Renames take effect only when a stack is redeployed (DockHand or manual), so each rename ships as its own reviewed PR.
- BREAKING per rename: jenkins `jenkins_network`→`jenkins_net`, sonarqube `sonarnet`→`sonar_net`, traefik `proxy`→`proxy_net`, homepage → `homelab_net`, beszel `beszel_socket`→`beszel-socket`.
- Leftover old networks/volumes on the host are not deleted automatically.
