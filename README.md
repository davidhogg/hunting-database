# hunting-database

PostgreSQL + PostGIS database for the Hunting App (Module A).

## Connection (AWS or local)

Database connection details are read from environment variables. Copy `.env.example` to `.env` and fill in values. **Do not commit `.env`**; it is listed in `.gitignore`.

- `POSTGRES_HOST` – RDS endpoint or `localhost` for Docker (e.g. `hunting-database.xxx.us-east-2.rds.amazonaws.com`)
- `POSTGRES_PORT` – default `5432`
- `POSTGRES_DB` – database name (e.g. `hunting-database`)
- `POSTGRES_USER` – database user
- `POSTGRES_PASSWORD` – database password
- `PGSSLMODE` – for AWS RDS use `verify-full`
- `PGSSLROOTCERT` – path to RDS CA bundle (e.g. `/certs/global-bundle.pem`)

Connection string form (with SSL for AWS):  
`postgresql://USER:PASSWORD@HOST:PORT/DB?sslmode=verify-full&sslrootcert=/certs/global-bundle.pem`

Or use the key=value form for `psql` (see commands below). Load `.env` before running migrations or seed.

## Prerequisites

- Docker (optional, for local PostGIS), or use AWS RDS with PostGIS enabled.

## Run PostgreSQL + PostGIS with Docker (local only)

```bash
docker run -d \
  --name hunting-db \
  -e POSTGRES_USER=hunting \
  -e POSTGRES_PASSWORD=hunting \
  -e POSTGRES_DB=hunting \
  -p 5432:5432 \
  postgis/postgis:16-3.4
```

Connection string: `postgresql://hunting:hunting@localhost:5432/hunting`

## Apply migrations

**AWS RDS** (from this repo root; load `.env` first). Password is passed via `PGPASSWORD` so special characters (e.g. `)`, `` ` ``) don't break the shell:

```bash
set -a && source ../.env && set +a
export PGPASSWORD="$POSTGRES_PASSWORD"
psql "host=$POSTGRES_HOST port=$POSTGRES_PORT dbname=$POSTGRES_DB user=$POSTGRES_USER sslmode=verify-full sslrootcert=$PGSSLROOTCERT" -f migrations/001_initial_schema.sql
unset PGPASSWORD
```

**Local Docker** (no SSL):  
`psql postgresql://hunting:hunting@localhost:5432/hunting -f migrations/001_initial_schema.sql`

## Seed data

After migrations, load sample data (with `.env` loaded):

```bash
set -a && source ../.env && set +a
export PGPASSWORD="$POSTGRES_PASSWORD"
psql "host=$POSTGRES_HOST port=$POSTGRES_PORT dbname=$POSTGRES_DB user=$POSTGRES_USER sslmode=verify-full sslrootcert=$PGSSLROOTCERT" -f seed/seed_data.sql
unset PGPASSWORD
```

## Schema and queries

- Schema specification: [docs/schema-spec.md](docs/schema-spec.md)
- Data contract for API: [docs/data-contract.md](docs/data-contract.md)
- Example queries: [seed/query_examples.sql](seed/query_examples.sql)
