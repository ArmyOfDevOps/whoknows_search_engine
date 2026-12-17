# ¿Who Knows?

A search engine from 2009, rewritten from Python/Flask to **Ruby + Sinatra** by the group ArmyOfDevOps.

| Folder | What it is |
|---|---|
| `app/` | The Sinatra app (routes in `app.rb`, HTML in `views/`, tests in `spec/`) |
| `src/` | The legacy Flask app, kept for reference while it is phased out |
| `monitoring/` | Prometheus and Grafana configuration |
| `deploy/` | Script that prepares a fresh Ubuntu server |
| `docs/` | OpenAPI specification and the SLA |

## Stack

Ruby 4.0, Sinatra, Puma, PostgreSQL 17, Docker Compose, Caddy (HTTPS), Prometheus, Grafana, GitHub Actions.

## Run it locally

```bash
docker compose -f compose.dev.yaml up --build
```

The app runs on http://localhost:8080 and restarts when a file in `app/` changes.

## Tests and linting

The tests need a PostgreSQL database. The easiest way is the one from `compose.dev.yaml`:

```bash
docker compose -f compose.dev.yaml up -d db
cd app
bundle install
DATABASE_URL=postgres://whoknows:whoknows@localhost:5432/whoknows bundle exec rspec
bundle exec rubocop
```

## Fill the search index

The scraper reads the pages in `app/scraper/urls.txt` and saves them in the `pages` table:

```bash
docker compose -f compose.prod.yaml exec app bundle exec ruby bin/scrape.rb
docker compose -f compose.prod.yaml exec app bundle exec ruby bin/scrape.rb --report   # top searches without results
```

## API documentation

`docs/openapi.json` is generated from the routes in `app.rb`:

```bash
cd app && bundle exec ruby bin/openapi.rb
```

## CI/CD

- **CI** (`.github/workflows/ci.yml`), on every pull request: RuboCop, Hadolint, ShellCheck, RSpec against PostgreSQL, build of the Docker image, smoke test of the container and a Trivy scan.
- **CD** (`.github/workflows/cd.yml`), on every push to `main`: pushes the image to `ghcr.io/armyofdevops/whoknows`, copies the compose setup to the VM, starts the new version and smoke tests the live site.

The CD workflow needs these repository settings:

| Name | Type | Value |
|---|---|---|
| `SERVER_HOST` | variable | IP address of the VM |
| `SERVER_USER` | variable | SSH user on the VM |
| `DOMAIN` | variable | Domain that points to the VM |
| `SSH_PRIVATE_KEY` | secret | Private key that can log in to the VM |
| `POSTGRES_PASSWORD` | secret | Password for the database |
| `SESSION_SECRET` | secret | At least 64 random characters |
| `GRAFANA_ADMIN_PASSWORD` | secret | Password for the Grafana admin user |

## Monitoring

Grafana runs at `https://<domain>/grafana/` with the dashboard "¿Who Knows?": requests, errors, response times, searches, registered users, CPU, memory and disk.

## Security breach

To force users to change their password (for example after a leak):

```bash
docker compose -f compose.prod.yaml exec db psql -U whoknows -c \
  "UPDATE users SET must_change_password = TRUE WHERE username IN ('user1', 'user2')"
```

These users see a security notice and can't use the site until they have chosen a new password.
