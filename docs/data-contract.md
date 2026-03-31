# Hunting App – Data Contract for Backend & UI Agents (Module A)

This document summarizes the **stable v1 schema** and **sample payload shapes** so Module C (FastAPI) and Module B (React) can implement against a known contract. For full column definitions and constraints, see [hunting-database/docs/schema-spec.md](../hunting-database/docs/schema-spec.md).

---

## 1. Table Summary

| Table                 | Purpose |
|-----------------------|---------|
| `app_user`           | Application user (linked to AWS Cognito `sub`); `admin` or `user` role |
| `site`               | Hunting sites, stands, POIs (point geometry) |
| `camera`             | Trail cameras (logical device; no fixed location) |
| `camera_placement`   | Camera at site from start_at to end_at (many-to-many; location optional) |
| `image_asset`        | Single image from a camera (path + metadata, species/sex; optional site_id at capture time) |
| `weather_observation` | One weather reading per time/site (historical/daily) |
| `weather_current`     | Latest current conditions per site (one row per site) |
| `weather_forecast`    | Forecast per site per timestep (one row per site per day) |
| `hunt`               | One hunt session (site, start/end, result, notes; optional FKs to two **weather_observation** rows for start/end snapshots) |
| `hunt_animal`        | One animal line during a hunt: **kind** `sighting` or `harvest` (optional image_id); renamed from `hunt_sighting` |
| `hunting_property`   | Named property boundary (MultiPolygon) with country/subdivision |
| `hunting_property_exclusion` | No-hunt zones within a property (Polygon) |
| `hunting_property_site` | Many-to-many junction between properties and sites |

**Geometry:** All coordinates are WGS 84 (EPSG:4326). Expose as `longitude` / `latitude` (or GeoJSON) in the API.

**Image files:** Stored on disk; `image_asset.file_path` is relative to an image root. API should resolve to a URL (e.g. `/static/images/` + `file_path`).

**Multi-user:** Every data table has an `owner_id` (FK → `app_user.id`). Row Level Security (RLS) ensures users see only their own data; admins see all. The `owner_id` column is **not** exposed in API responses — it is set automatically by the backend from the authenticated user's JWT.

---

## 2. Sample JSON Shapes (for API responses)

### 2.1 Site

```json
{
  "id": "a0000001-0001-4000-8000-000000000001",
  "name": "North Stand",
  "type": "stand",
  "latitude": 44.22,
  "longitude": -79.45,
  "notes": "Good visibility east and south",
  "created_at": "2024-01-01T00:00:00Z",
  "updated_at": "2024-01-01T00:00:00Z"
}
```

### 2.2 Camera

Camera has no built-in site or location; for map display the API resolves **current placement** (from `camera_placement` for the requested or current time) and returns lat/lon and site_id there.

```json
{
  "id": "b0000001-0001-4000-8000-000000000001",
  "name": "North Stand Cam",
  "description": "Facing east from stand",
  "metadata": null,
  "created_at": "2024-01-01T00:00:00Z",
  "updated_at": "2024-01-01T00:00:00Z"
}
```

**For map/list endpoints**, include resolved placement (e.g. `site_id`, `latitude`, `longitude`, `placement_start_at`, `placement_end_at`) from the active `camera_placement` row.

### 2.3 Image asset

```json
{
  "id": "c0000001-0001-4000-8000-000000000001",
  "camera_id": "b0000001-0001-4000-8000-000000000001",
  "site_id": "a0000001-0001-4000-8000-000000000001",
  "file_path": "2024/01/north_001.jpg",
  "image_url": "/static/images/2024/01/north_001.jpg",
  "captured_at": "2024-01-15T06:30:00Z",
  "species": "deer",
  "sex": "male",
  "confidence": null,
  "temperature": -5.0,
  "metadata": null,
  "created_at": "2024-01-01T00:00:00Z",
  "updated_at": "2024-01-01T00:00:00Z"
}
```

*(Backend adds `image_url` from base URL + `file_path`.)*

### 2.4 Weather observation

```json
{
  "id": "d0000001-0001-4000-8000-000000000001",
  "site_id": "a0000001-0001-4000-8000-000000000001",
  "observed_at": "2024-01-15T00:00:00Z",
  "temperature": -6.0,
  "wind_speed": 12.0,
  "wind_direction": 270,
  "precipitation": 0.0,
  "temp_max_c": -3.0,
  "temp_min_c": -9.0,
  "total_precip_mm": 0.0,
  "snow_on_ground_cm": 15.0,
  "max_gust_speed_kmh": 35.0,
  "max_gust_direction_deg": 260,
  "metadata": { "provider": "Open-Meteo" },
  "created_at": "2024-01-01T00:00:00Z"
}
```

### 2.5 Weather current (one per site)

```json
{
  "id": "wc00001-0001-4000-8000-000000000001",
  "site_id": "a0000001-0001-4000-8000-000000000001",
  "updated_at": "2024-01-15T12:00:00Z",
  "temperature": 2.5,
  "precipitation": 0.0,
  "weather_code": 0,
  "wind_speed_kmh": 15.0,
  "wind_direction": 270,
  "wind_gusts_kmh": 22.0,
  "metadata": { "provider": "Open-Meteo" }
}
```

### 2.6 Weather forecast (per site per day)

```json
{
  "id": "wf00001-0001-4000-8000-000000000001",
  "site_id": "a0000001-0001-4000-8000-000000000001",
  "forecast_for": "2024-01-16T00:00:00Z",
  "temperature_max_c": 3.0,
  "temperature_min_c": -2.0,
  "precipitation_probability": 20,
  "precipitation_sum_mm": 0.0,
  "weather_code": 1,
  "wind_speed_kmh_max": 18.0,
  "wind_direction_dominant": 250,
  "metadata": { "provider": "Open-Meteo" }
}
```

### 2.7 Hunt

```json
{
  "id": "e0000001-0001-4000-8000-000000000001",
  "site_id": "a0000001-0001-4000-8000-000000000001",
  "site_name": "North Stand",
  "start_time": "2024-01-15T06:00:00Z",
  "end_time": "2024-01-15T10:00:00Z",
  "result": "no_harvest",
  "notes": "Cold morning, saw one male deer at 6:45",
  "weather_start": {
    "id": "w0000001-0001-4000-8000-000000000001",
    "observed_at": "2024-01-15T06:00:00Z",
    "temperature": -6.0,
    "wind_speed": 12.0,
    "wind_direction": 270
  },
  "weather_end": null,
  "animals": [
    {
      "id": "f0000001-0001-4000-8000-000000000001",
      "kind": "sighting",
      "species": "deer",
      "sex": "male",
      "count": 1,
      "image_id": "c0000001-0001-4000-8000-000000000001",
      "notes": "6:45 east side"
    }
  ],
  "created_at": "2024-01-01T00:00:00Z",
  "updated_at": "2024-01-01T00:00:00Z"
}
```

Responses may still include a **`sightings`** key as an alias of **`animals`** for backward compatibility.

### 2.8 User profile (`GET /me`)

```json
{
  "id": "02327a1a-7940-4740-9f2b-b15150a66407",
  "email": "dr.dhogg@gmail.com",
  "display_name": "Admin",
  "role": "admin"
}
```

Returned for the currently authenticated user. The `id` is the `app_user.id` (not the Cognito `sub`).

### 2.9 Hunting property

```json
{
  "id": "hp000001-0001-4000-8000-000000000001",
  "name": "Cottage",
  "country_code": "CA",
  "subdivision_code": "CA-ON",
  "notes": null,
  "boundary": { "type": "MultiPolygon", "coordinates": [ ... ] },
  "exclusions": [
    {
      "id": "ex000001-0001-4000-8000-000000000001",
      "label": "Neighbour's land",
      "reason": "No permission",
      "geometry": { "type": "Polygon", "coordinates": [ ... ] }
    }
  ],
  "site_ids": ["a0000001-0001-4000-8000-000000000001"],
  "created_at": "2024-01-01T00:00:00Z",
  "updated_at": "2024-01-01T00:00:00Z"
}
```

---

## 3. Schema change process

- **Version:** Schema spec and this contract are v1.7 (hunt weather FKs, **hunt_animal** + `kind`; v1.6 app_user, owner_id, RLS, Cognito auth). Earlier: v1.5 (hunting property), v1.4 (weather_current/forecast), v1.2 (sex = male/female; camera-site many-to-many).
- **Changes:** Any change to tables or column semantics will be documented in [hunting-database/docs/schema-spec.md](../hunting-database/docs/schema-spec.md) change log and reflected here (new or updated sample shapes).
- **Backend/UI:** Module C and B should rely on this contract for request/response shapes; when the schema evolves, the API spec and this doc will be updated together.

---

## 4. Error contract (API)

The backend now standardizes API errors with this envelope for migrated business-error paths:

```json
{
  "error": {
    "code": "string",
    "message": "string"
  }
}
```

For framework-level request validation failures (422), responses include the same `error` envelope plus a compatibility `detail` payload:

```json
{
  "error": {
    "code": "invalid_request",
    "message": "Validation failed"
  },
  "detail": [ /* FastAPI validation details */ ]
}
```

Some non-migrated default HTTPException paths may still return `{"detail": ...}`.

---

## 5. High-level diagrams

### 5.1 Database ER (high level)

```mermaid
erDiagram
    app_user ||--o{ site : owns
    app_user ||--o{ camera : owns
    app_user ||--o{ image_asset : owns
    app_user ||--o{ weather_observation : owns
    app_user ||--o{ weather_current : owns
    app_user ||--o{ weather_forecast : owns
    app_user ||--o{ hunt : owns
    app_user ||--o{ hunt_animal : owns
    app_user ||--o{ hunting_property : owns
    app_user ||--o{ hunting_property_exclusion : owns
    app_user ||--o{ hunting_property_site : owns

    camera ||--o{ camera_placement : placed
    site ||--o{ camera_placement : hosts
    camera ||--o{ image_asset : captures
    site ||--o{ weather_observation : observed_at
    site ||--o| weather_current : current_at
    site ||--o{ weather_forecast : forecast_at
    site ||--o{ hunt : used_for
    hunt }o--o| weather_observation : weather_start
    hunt }o--o| weather_observation : weather_end
    hunt ||--o{ hunt_animal : has
    image_asset ||--o{ hunt_animal : referenced_by
    hunting_property ||--o{ hunting_property_exclusion : has
    hunting_property ||--o{ hunting_property_site : links
    site ||--o{ hunting_property_site : links
```

### 5.2 Application architecture (high level)

```mermaid
flowchart LR
    FE[Frontend SPA\nReact + TypeScript + Vite]
    BE[Backend API\nFastAPI (Python)]
    DB[(PostgreSQL + PostGIS)]
    IMG[(Image storage\nS3 in prod / local static in dev)]
    COG[Cognito\nJWT auth]
    WX[Open-Meteo\nweather provider]

    FE -->|HTTPS JSON API| BE
    FE -->|Sign-in / tokens| COG
    BE -->|JWT verification + user mapping| COG
    BE -->|SQL + spatial queries| DB
    BE -->|Read/write image metadata| DB
    BE -->|Serve/resolve image URLs| IMG
    BE -->|Fetch weather data| WX
```
