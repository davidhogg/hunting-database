-- Hunting App – Example queries for backend/API (Module A)
-- Use these as reference when implementing FastAPI endpoints.
-- All geometry is WGS 84 (SRID 4326).

-- =============================================================================
-- 1. Images by camera + date range + species/sex (optional site_id filter)
-- =============================================================================
-- GET /images?camera_id=...&site_id=...&from=...&to=...&species=...&sex=...
SELECT id, camera_id, site_id, file_path, captured_at, species, sex, temperature, metadata
FROM image_asset
WHERE camera_id = 'b0000001-0001-4000-8000-000000000001'
  AND captured_at >= '2024-01-01'::timestamptz
  AND captured_at <  '2024-02-01'::timestamptz
  AND (species IS NULL OR species = 'deer')
  AND (sex IS NULL OR sex = 'male')
ORDER BY captured_at DESC;

-- =============================================================================
-- 2. Cameras and sites within a bounding box (for map view)
-- =============================================================================
-- GET /cameras?min_lon=...&min_lat=...&max_lon=...&max_lat=...&at_time=... (optional)
-- Returns cameras with id, name, current placement site_id and location (from camera_placement; use placement.location or site.geom).
-- "Current" = placement where at_time (or now()) between start_at and end_at; if multiple, pick latest start_at.
WITH current_placement AS (
    SELECT DISTINCT ON (cp.camera_id)
           cp.camera_id, cp.site_id, cp.location, cp.start_at, cp.end_at
    FROM camera_placement cp
    WHERE (cp.end_at IS NULL OR cp.end_at >= '2024-01-15'::timestamptz)
      AND cp.start_at <= '2024-01-15'::timestamptz
    ORDER BY cp.camera_id, cp.start_at DESC
)
SELECT c.id, c.name, cp.site_id,
       ST_X(COALESCE(cp.location, s.geom)::geometry) AS lon,
       ST_Y(COALESCE(cp.location, s.geom)::geometry) AS lat
FROM camera c
JOIN current_placement cp ON cp.camera_id = c.id
LEFT JOIN site s ON s.id = cp.site_id
WHERE COALESCE(cp.location, s.geom) && ST_MakeEnvelope(-79.46, 44.21, -79.44, 44.23, 4326);

-- GET /sites?min_lon=...&min_lat=...&max_lon=...&max_lat=...
SELECT s.id, s.name, s.type, s.notes,
       ST_X(s.geom::geometry) AS lon,
       ST_Y(s.geom::geometry) AS lat
FROM site s
WHERE s.geom && ST_MakeEnvelope(-79.46, 44.21, -79.44, 44.23, 4326);

-- =============================================================================
-- 3. Cameras within a radius of a point (use current placement for location)
-- =============================================================================
-- GET /cameras/near?lon=...&lat=...&radius_km=...&at_time=...
WITH current_placement AS (
    SELECT DISTINCT ON (cp.camera_id)
           cp.camera_id, cp.site_id, cp.location
    FROM camera_placement cp
    WHERE (cp.end_at IS NULL OR cp.end_at >= now())
      AND cp.start_at <= now()
    ORDER BY cp.camera_id, cp.start_at DESC
)
SELECT c.id, c.name, cp.site_id,
       ST_X(COALESCE(cp.location, s.geom)::geometry) AS lon,
       ST_Y(COALESCE(cp.location, s.geom)::geometry) AS lat,
       ST_Distance(COALESCE(cp.location::geography, s.geom::geography), ST_SetSRID(ST_MakePoint(-79.451, 44.219), 4326)::geography) / 1000.0 AS distance_km
FROM camera c
JOIN current_placement cp ON cp.camera_id = c.id
JOIN site s ON s.id = cp.site_id
WHERE ST_DWithin(COALESCE(cp.location::geography, s.geom::geography), ST_SetSRID(ST_MakePoint(-79.451, 44.219), 4326)::geography, 5000)
ORDER BY distance_km;

-- =============================================================================
-- 4. Weather time series for a site and date range
-- =============================================================================
-- GET /weather?site_id=...&from=...&to=...
SELECT id, site_id, observed_at, temperature, wind_speed, wind_direction, precipitation
FROM weather_observation
WHERE site_id = 'a0000001-0001-4000-8000-000000000001'
  AND observed_at >= '2024-01-01'::timestamptz
  AND observed_at <  '2024-02-01'::timestamptz
ORDER BY observed_at;

-- =============================================================================
-- 5. List hunts with nested sightings (for GET /hunts and GET /hunts/:id)
-- =============================================================================
-- GET /hunts (list)
SELECT h.id, h.site_id, h.start_time, h.end_time, h.result, h.species_harvested, h.notes,
       s.name AS site_name
FROM hunt h
LEFT JOIN site s ON s.id = h.site_id
ORDER BY h.start_time DESC;

-- GET /hunts/:id (single hunt with sightings)
SELECT h.id, h.site_id, h.start_time, h.end_time, h.result, h.species_harvested, h.notes,
       s.name AS site_name,
       hs.id AS sighting_id, hs.species AS sighting_species, hs.sex AS sighting_sex, hs.count, hs.notes AS sighting_notes, hs.image_id
FROM hunt h
LEFT JOIN site s ON s.id = h.site_id
LEFT JOIN hunt_sighting hs ON hs.hunt_id = h.id
WHERE h.id = 'e0000001-0001-4000-8000-000000000001';

-- =============================================================================
-- 6. Image count per camera (for map popup summary)
-- =============================================================================
SELECT c.id, c.name, COUNT(i.id) AS image_count
FROM camera c
LEFT JOIN image_asset i ON i.camera_id = c.id
GROUP BY c.id, c.name;
