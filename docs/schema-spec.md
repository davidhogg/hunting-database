# Hunting App – Database Schema Spec (Module A)

**Version:** 1.7  
**SRID:** EPSG:4326 (WGS 84) for all geometry columns

---

## 1. Entities and Relationships

```mermaid
erDiagram
    app_user ||--o{ site : "owns"
    app_user ||--o{ camera : "owns"
    app_user ||--o{ hunting_property : "owns"
    hunting_property ||--o{ hunting_property_site : "includes"
    site ||--o{ hunting_property_site : "member of"
    hunting_property ||--o{ hunting_property_exclusion : "has"
    site ||--o{ camera_placement : "hosts"
    camera ||--o{ camera_placement : "placed at"
    site ||--o{ weather_observation : "at"
    camera ||--o{ image_asset : "captures"
    image_asset }o--o| site : "at capture time"
    site ||--o{ hunt : "at"
    hunt }o--o| weather_observation : "weather_start"
    hunt }o--o| weather_observation : "weather_end"
    hunt ||--o{ hunt_animal : "has"
    hunt_animal }o--|| image_asset : "optional ref"
```

- **app_user**: Application user linked to an AWS Cognito identity. Every data row references an `app_user` via `owner_id`.
- **site**: Hunting site, point of interest, or general location (stand, trail, feeder, etc.).
- **camera**: Trail camera (logical device). No fixed site or location; placement over time is in **camera_placement**.
- **camera_placement**: Junction table for camera–site many-to-many. One row = one camera at one site for a period (start_at, end_at). Optional point geometry for exact position at that site.
- **image_asset**: Single image from a camera; has camera_id and captured_at; optional **site_id** (site where the camera was when the image was taken). Has metadata, species/sex, etc.
- **weather_observation**: One weather reading at a time for a site or region.
- **hunt**: One hunting session (start/end, site, result, notes). Optional FKs to **weather_observation** for immutable start/end snapshots (`weather_observation_start_id`, `weather_observation_end_id`).
- **hunt_animal**: One animal line during a hunt — **kind** `sighting` or `harvest` (same columns as legacy `hunt_sighting`); optionally references an image.

---

## 2. Table Definitions

### 2.0 `app_user`

| Column       | Type           | Nullable | Description |
|-------------|----------------|----------|-------------|
| id          | UUID           | NO       | Primary key (default gen_random_uuid()) |
| cognito_sub | VARCHAR(255)   | YES      | AWS Cognito `sub` claim (UNIQUE) |
| email       | VARCHAR(320)   | YES      | User's email address |
| display_name| VARCHAR(255)   | YES      | Display name |
| role        | VARCHAR(20)    | NO       | `admin` or `user` (default `user`) |
| created_at  | TIMESTAMPTZ    | NO       | Default now() |

**Indexes:** Primary key on `id`, UNIQUE on `cognito_sub`.  
**RLS:** Enabled but NOT forced (application-level auth guards protect access).

---

### `owner_id` (all data tables)

Every data table (`site`, `camera`, `camera_placement`, `image_asset`, `weather_observation`, `weather_current`, `weather_forecast`, `hunt`, `hunt_animal`, `hunting_property`, `hunting_property_exclusion`, `hunting_property_site`) has:

| Column   | Type | Nullable | Description |
|----------|------|----------|-------------|
| owner_id | UUID | NO       | FK → app_user.id; the user who owns this row |

**Indexes:** B-tree on `owner_id` per table (for RLS filtering).

---

### 2.1 `site`

| Column       | Type           | Nullable | Description |
|-------------|----------------|----------|-------------|
| id          | UUID           | NO       | Primary key (default gen_random_uuid()) |
| name        | VARCHAR(255)   | NO       | Display name |
| type        | VARCHAR(50)    | YES      | e.g. `stand`, `trail`, `Feeder`, `blind`, `other` (legacy: `feeding_area`, `Feeding Area`) |
| geom        | GEOMETRY(POINT, 4326) | YES | Location (WGS 84) |
| notes       | TEXT           | YES      | Free-form notes |
| created_at  | TIMESTAMPTZ    | NO       | Default now() |
| updated_at  | TIMESTAMPTZ    | NO       | Default now() |

**Indexes:** Primary key on `id`, spatial index on `geom`.

---

### 2.2 `camera`

| Column       | Type           | Nullable | Description |
|-------------|----------------|----------|-------------|
| id          | UUID           | NO       | Primary key |
| name        | VARCHAR(255)   | NO       | e.g. "North Trail Cam 1" |
| description | TEXT           | YES      | Free-form description |
| metadata    | JSONB          | YES      | Device-specific (model, settings, etc.) |
| created_at  | TIMESTAMPTZ    | NO       | Default now() |
| updated_at  | TIMESTAMPTZ    | NO       | Default now() |

**Indexes:** Primary key on `id`.  
**Note:** A camera has no fixed site or location; use **camera_placement** for "camera at site from start_at to end_at" and for location at a given time.

---

### 2.3 `camera_placement`

| Column       | Type                 | Nullable | Description |
|-------------|----------------------|----------|-------------|
| id          | UUID                 | NO       | Primary key |
| camera_id   | UUID                 | NO       | FK → camera.id |
| site_id     | UUID                 | NO       | FK → site.id |
| start_at    | TIMESTAMPTZ          | NO       | When the camera was placed at this site |
| end_at      | TIMESTAMPTZ          | YES      | When it was removed (NULL = still there) |
| location    | GEOMETRY(POINT, 4326)| YES      | Optional exact position at this site (else use site.geom) |
| notes       | TEXT                 | YES      | Free-form notes |
| created_at  | TIMESTAMPTZ          | NO       | Default now() |
| updated_at  | TIMESTAMPTZ          | NO       | Default now() |

**Indexes:** Primary key on `id`, FK on `camera_id`, FK on `site_id`, B-tree on (camera_id, start_at), B-tree on (site_id, start_at), spatial on `location`.  
**Business rule:** For a given camera, placement periods (start_at, end_at) should not overlap (enforce in app or with an EXCLUDE constraint if desired).

---

### 2.4 `image_asset`

| Column        | Type              | Nullable | Description |
|---------------|-------------------|----------|-------------|
| id            | UUID              | NO       | Primary key |
| camera_id     | UUID              | NO       | FK → camera.id |
| site_id       | UUID              | YES      | FK → site.id; site where camera was when image was taken (from placement at captured_at) |
| file_path     | VARCHAR(1024)     | NO       | Relative path from image root (e.g. `2024/01/cam1_001.jpg`) |
| captured_at   | TIMESTAMPTZ       | NO       | When the image was taken |
| species       | VARCHAR(50)       | YES      | e.g. `deer`, `moose`, `bear`, `turkey`, `unknown` |
| sex           | VARCHAR(20)       | YES      | Use `male` or `female` for all species (e.g. deer, moose). UI may show "buck"/"doe" for deer as display labels only. |
| confidence    | NUMERIC(3,2)      | YES      | 0–1 if from automated classification |
| location      | GEOMETRY(POINT, 4326) | YES  | From EXIF or camera |
| temperature   | NUMERIC(5,2)     | YES      | °C at capture time (from camera/EXIF) |
| metadata      | JSONB             | YES      | EXIF, camera ID from device, moon phase, etc. |
| created_at    | TIMESTAMPTZ      | NO       | Default now() |
| updated_at    | TIMESTAMPTZ      | NO       | Default now() |

**Indexes:** Primary key on `id`, FK on `camera_id`, FK on `site_id`, B-tree on `captured_at`, B-tree on `species`, spatial on `location`, composite (camera_id, captured_at) for common filters.

---

### 2.6 `weather_observation`

| Column                 | Type           | Nullable | Description |
|------------------------|----------------|----------|-------------|
| id                     | UUID           | NO       | Primary key |
| site_id                | UUID           | YES      | FK → site.id (NULL = region-wide) |
| observed_at            | TIMESTAMPTZ    | NO       | Time of observation (for daily data use date at 00:00 UTC) |
| temperature            | NUMERIC(5,2)   | YES      | °C (for daily imports = mean) |
| wind_speed             | NUMERIC(5,2)   | YES      | km/h (or consistent unit) |
| wind_direction         | INTEGER        | YES      | Degrees 0–360 |
| precipitation          | NUMERIC(6,2)   | YES      | mm (for daily = daily total) |
| temp_max_c             | NUMERIC(5,2)   | YES      | Daily max temperature (°C) |
| temp_min_c             | NUMERIC(5,2)   | YES      | Daily min temperature (°C) |
| total_precip_mm        | NUMERIC(6,2)   | YES      | Daily total precipitation (mm) |
| snow_on_ground_cm      | NUMERIC(6,2)   | YES      | Snow on ground (cm) |
| max_gust_speed_kmh     | NUMERIC(5,2)   | YES      | Speed of max gust (km/h) |
| max_gust_direction_deg | INTEGER        | YES      | Direction of strongest gust (0–360°) |
| metadata               | JSONB          | YES      | Source, conditions, etc. (e.g. provider, station_id) |
| created_at             | TIMESTAMPTZ    | NO       | Default now() |

**Indexes:** Primary key on `id`, FK on `site_id`, B-tree on `observed_at`, composite (site_id, observed_at); unique partial index on (site_id, observed_at) WHERE site_id IS NOT NULL for upserts.

---

### 2.7 `hunt`

| Column       | Type           | Nullable | Description |
|-------------|----------------|----------|-------------|
| id           | UUID           | NO       | Primary key |
| site_id      | UUID           | YES      | FK → site.id |
| start_time   | TIMESTAMPTZ    | NO       | Hunt start |
| end_time     | TIMESTAMPTZ    | NO       | Hunt end |
| result       | VARCHAR(50)    | YES      | e.g. `harvest`, `no_harvest`, `sighted` |
| weather_observation_start_id | UUID | YES | FK → weather_observation.id; dedicated row for conditions at hunt start (`ON DELETE SET NULL`) |
| weather_observation_end_id   | UUID | YES | FK → weather_observation.id; dedicated row for conditions at hunt end (`ON DELETE SET NULL`) |
| notes        | TEXT           | YES      | Free-form notes |
| created_at   | TIMESTAMPTZ    | NO       | Default now() |
| updated_at   | TIMESTAMPTZ    | NO       | Default now() |

**Indexes:** Primary key on `id`, FK on `site_id`, B-tree on `start_time`, `end_time`, B-tree on `weather_observation_start_id` and `weather_observation_end_id`.

**Note:** Legacy `species_harvested` was removed; harvest species live in **hunt_animal** rows with `kind = 'harvest'`.

---

### 2.8 `hunt_animal`

| Column       | Type           | Nullable | Description |
|-------------|----------------|----------|-------------|
| id          | UUID           | NO       | Primary key |
| hunt_id     | UUID           | NO       | FK → hunt.id |
| kind        | VARCHAR(20)    | NO       | `sighting` or `harvest` (CHECK constraint) |
| species     | VARCHAR(50)    | YES      | e.g. `deer`, `moose` |
| sex         | VARCHAR(20)    | YES      | `male` or `female` (buck/doe are deer-specific; store as male/female) |
| count       | INTEGER        | YES      | Number seen or harvested |
| image_id    | UUID           | YES      | FK → image_asset.id (optional) |
| geom        | GEOMETRY(POINT, 4326) | YES | Where seen (optional) |
| notes       | TEXT           | YES      | Free-form |
| created_at  | TIMESTAMPTZ    | NO       | Default now() |
| updated_at  | TIMESTAMPTZ    | NO       | Default now() |

**Indexes:** Primary key on `id`, FK on `hunt_id`, FK on `image_id`, spatial on `geom`.

**Migration:** Table renamed from `hunt_sighting`; `kind` added with default `sighting`; former `hunt.species_harvested` backfilled as harvest rows.

---

### 2.9 `weather_current`

| Column           | Type         | Nullable | Description |
|------------------|--------------|----------|-------------|
| id               | UUID         | NO       | Primary key |
| site_id          | UUID         | NO       | FK → site.id, UNIQUE (one row per site) |
| updated_at       | TIMESTAMPTZ  | NO       | When this snapshot was fetched |
| temperature      | NUMERIC(5,2) | YES      | °C |
| precipitation    | NUMERIC(6,2) | YES      | mm (current interval) |
| weather_code     | INTEGER      | YES      | WMO code (0=clear, 61=rain, 71=snow, …) |
| wind_speed_kmh   | NUMERIC(5,2) | YES      | km/h |
| wind_direction   | INTEGER      | YES      | Degrees 0–360 |
| wind_gusts_kmh   | NUMERIC(5,2) | YES      | km/h |
| metadata         | JSONB        | YES      | e.g. `{"provider": "Open-Meteo"}` |

**Indexes:** Primary key on `id`, UNIQUE on `site_id` (for upsert by site_id).

---

### 2.10 `weather_forecast`

| Column                    | Type         | Nullable | Description |
|---------------------------|--------------|----------|-------------|
| id                        | UUID         | NO       | Primary key |
| site_id                   | UUID         | NO       | FK → site.id |
| forecast_for              | TIMESTAMPTZ  | NO       | The day (00:00) or hour this forecast is for |
| temperature_max_c         | NUMERIC(5,2) | YES      | °C |
| temperature_min_c         | NUMERIC(5,2) | YES      | °C |
| precipitation_probability | INTEGER      | YES      | 0–100 % |
| precipitation_sum_mm      | NUMERIC(6,2) | YES      | mm |
| weather_code              | INTEGER      | YES      | WMO (type/condition) |
| wind_speed_kmh_max        | NUMERIC(5,2) | YES      | km/h (if available) |
| wind_direction_dominant   | INTEGER      | YES      | Degrees 0–360 (if available) |
| metadata                  | JSONB        | YES      | e.g. provider |

**Indexes:** Primary key on `id`, FK on `site_id`, UNIQUE on (site_id, forecast_for) for idempotent upserts.

---

## 3. Geospatial Model

- **SRID:** All geometry columns use **EPSG:4326** (WGS 84). Use `GEOMETRY(POINT, 4326)` for points.
- **Tables with geometry:**
  - `site.geom` – point (or could be polygon in future; v1 point only).
  - `camera_placement.location` – point (optional; exact position at that site; else use site.geom).
  - `image_asset.location` – point (optional; from EXIF or camera).
  - `hunt_animal.geom` – point (optional; where animal was seen or harvested).
- **Camera location at a given time:** Resolve via the active `camera_placement` (where `captured_at` or query time is between `start_at` and `end_at`); use `camera_placement.location` if set, else `site.geom`.
- **Spatial indexes:** Create a GIST index on each geometry column for bounding-box and distance queries.

---

## 4. Metadata Strategy

- **First-class columns:** Core fields used in filters and UI (species, sex, captured_at, temperature, wind_*, etc.) are normal columns.
- **JSONB `metadata`:** Used for:
  - **camera:** Model, serial number, settings.
  - **image_asset:** Full EXIF blob, moon phase, device-specific tags.
  - **weather_observation:** Source identifier, raw API response snippet.
- Keep filterable and display-critical fields as columns; use `metadata` for extensibility.

---

## 5. Example Rows (Conceptual)

**site**
| id   | name          | type  | geom           | notes        |
|------|---------------|-------|----------------|--------------|
| uuid1| North Stand   | stand | POINT(-79.4 44.2) | Good visibility |

**camera**
| id   | name             | description   |
|------|------------------|---------------|
| uuid2| North Trail Cam  | Facing east   |

**camera_placement**
| id   | camera_id | site_id | start_at          | end_at            | location         |
|------|-----------|---------|-------------------|-------------------|------------------|
| uuid2p| uuid2    | uuid1   | 2024-01-01 00:00  | 2024-02-01 00:00  | POINT(-79.401 44.201) |

**image_asset**
| id   | camera_id | site_id | file_path        | captured_at         | species | sex   | temperature |
|------|-----------|---------|------------------|---------------------|---------|-------|-------------|
| uuid3| uuid2     | uuid1   | 2024/01/cam1.jpg | 2024-01-15 06:30:00 | deer    | male  | -5.00       |

**weather_observation**
| id   | site_id | observed_at         | temperature | wind_speed | wind_direction | precipitation |
|------|---------|---------------------|-------------|------------|----------------|---------------|
| uuid4| uuid1   | 2024-01-15 07:00:00 | -6.00       | 12.00      | 270            | 0.00          |

**hunt**
| id   | site_id | start_time          | end_time            | result     | weather_observation_start_id | weather_observation_end_id | notes   |
|------|---------|---------------------|---------------------|------------|------------------------------|----------------------------|---------|
| uuid5| uuid1   | 2024-01-15 06:00:00 | 2024-01-15 10:00:00 | no_harvest | uuid4a                       | uuid4b                     | Cold AM |

**hunt_animal**
| id   | hunt_id | kind     | species | sex  | count | notes      |
|------|---------|----------|---------|------|-------|------------|
| uuid6| uuid5   | sighting | deer    | male | 1     | 6:45, east |

---

## 6. Hunting property (managed land)

- **`hunting_property`**: `name` (case-insensitive unique per `owner_id` via unique index on `(owner_id, LOWER(name))`; migration `016_hunting_property_name_per_owner.sql`), `country_code` (ISO 3166-1 alpha-2), optional `subdivision_code` (ISO 3166-2), `boundary` `GEOMETRY(MULTIPOLYGON, 4326)`, `notes`, timestamps. GIST on `boundary`.
- **`hunting_property_exclusion`**: labeled no-hunt polygons (`label`, `reason`, `geom` `POLYGON, 4326`) inside the outer boundary; huntable area = boundary minus union of exclusions (enforced in Module C).
- **`hunting_property_site`**: many-to-many between sites and properties. Every site must keep at least one row; deletes that would orphan sites are blocked in the API.
- **Migration `005_hunting_property.sql`**: creates tables and seeds **Cottage** around existing site points, linking all sites.

---

## 7. Row Level Security (RLS)

All data tables have RLS **enabled and forced** (migration `007_rls_policies.sql`). The backend sets two session variables per transaction:

```sql
SET LOCAL app.user_id   = '<uuid>';
SET LOCAL app.user_role = 'admin' | 'user';
```

Two policies per table:

| Policy            | Effect |
|-------------------|--------|
| `owner_isolation` | Users see only rows where `owner_id = current_setting('app.user_id')::uuid` |
| `admin_bypass`    | Admins (`app.user_role = 'admin'`) see all rows |

`app_user` has RLS enabled but **not forced** — the application role can always read/write it; access is guarded at the application layer.

---

## 8. Change Log

| Version | Date       | Changes |
|---------|------------|---------|
| 1.0     | 2025-03-13 | Initial schema (sites, cameras, images, weather, hunts, sightings). |
| 1.1     | 2025-03-13 | Camera–site many-to-many via camera_placement; camera no longer has site_id/location; image_asset gains optional site_id. |
| 1.2     | 2025-03-13 | Sex stored as `male` or `female` for all species; buck/doe/bull/cow reserved for UI display (e.g. deer only). |
| 1.3     | 2025-03-17 | weather_observation: daily columns (temp_max_c, temp_min_c, total_precip_mm, snow_on_ground_cm, max_gust_*); unique (site_id, observed_at) for upserts. |
| 1.4     | 2025-03-17 | weather_current (one row per site: current conditions); weather_forecast (one row per site per timestep). Open-Meteo integration. |
| 1.5     | 2025-03-20 | Hunting property + exclusions + junction; site create requires property membership; ISO region fields. |
| 1.6     | 2026-03-22 | Multi-user: `app_user` table, `owner_id` on all data tables, RLS policies (owner isolation + admin bypass). AWS Cognito authentication. |
| 1.7     | 2026-03-31 | `hunt`: optional `weather_observation_start_id` / `weather_observation_end_id`; drop `species_harvested`. `hunt_sighting` renamed to **hunt_animal** with `kind` (`sighting` \| `harvest`). |
