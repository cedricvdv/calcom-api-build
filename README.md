# calcom-api-build

Builds Cal.com API v2 Docker image via GitHub Actions and publishes to GHCR.

Le Mac Mini M1 (8 GB RAM) ne peut pas builder Cal.com from source localement
sans OOM. Ce repo offload le build sur les runners GH Actions (7 GB RAM,
Ubuntu x86_64) et publie l'image résultante sur `ghcr.io/cedricvdv/calcom-api`.

## Usage

### Image disponible
```
ghcr.io/cedricvdv/calcom-api:latest      ← dernière version Cal.com pinnée
ghcr.io/cedricvdv/calcom-api:v6.2.0      ← tag spécifique (matche le web container)
```

### Pull et run sur Mac Mini

Dans `~/homelab-tools/_stack/calcom/docker-compose.yml`, remplacer le block `build:`
du service `calcom-api` par :

```yaml
calcom-api:
  image: ghcr.io/cedricvdv/calcom-api:latest
  # ... le reste reste identique (network_mode, environment, depends_on...)
```

Puis :
```bash
docker pull ghcr.io/cedricvdv/calcom-api:latest
docker compose up -d calcom-redis calcom-api
```

## Mettre à jour la version Cal.com

1. Modifier `CALCOM_VERSION` (ex: `v6.2.0` → `v6.3.0`)
2. Commit + push
3. GH Actions rebuild et publie automatiquement
4. Sur Mac Mini : `docker pull ghcr.io/cedricvdv/calcom-api:latest && docker compose up -d calcom-api`
   (ou Watchtower fait ça automatiquement si activé)

## Pourquoi un Dockerfile patché

Le Dockerfile upstream `apps/api/v2/Dockerfile` du monorepo Cal.com échoue pour 3 raisons :

1. **Base Alpine** sans `python3 make g++` → modules natifs (deasync, sqlite3, swc-core)
   ne compilent pas. Notre patch passe à `node:20-bookworm-slim` (Debian) avec apt-get.

2. **Yarn 4 default `networkConcurrency=50`** → drops TLS handshakes sous charge sur
   runners contraints. Patch : `YARN_NETWORK_CONCURRENCY=8 + YARN_HTTP_TIMEOUT=600s`.

3. **deasync@0.1.31** ne compile pas sur Alpine ARM64. Debian glibc résout ça.

Voir `Dockerfile` pour les détails commentés.

## Trigger manuellement un build

```bash
gh workflow run build.yml
# Avec une autre version de Cal.com :
gh workflow run build.yml -f calcom_ref=v6.1.15
```
