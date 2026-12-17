CREATE TABLE IF NOT EXISTS dim_lines (
    line_id SERIAL PRIMARY KEY,
    line_number VARCHAR(20) NOT NULL UNIQUE,
    vehicle_type VARCHAR(20) NOT NULL
);

CREATE TABLE IF NOT EXISTS dim_vehicles (
    vehicle_id SERIAL PRIMARY KEY,
    vehicle_number VARCHAR(20) NOT NULL UNIQUE,
    brigade VARCHAR(20)
);

CREATE TABLE IF NOT EXISTS staging_raw_positions (
    id BIGSERIAL PRIMARY KEY,
    line_number VARCHAR(20),
    vehicle_number VARCHAR(20),
    brigade VARCHAR(20),
    vehicle_type VARCHAR(20),
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    gps_timestamp TIMESTAMP,
    ingested_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS fact_positions (
    position_id BIGSERIAL PRIMARY KEY,
    line_id INT REFERENCES dim_lines(line_id),
    vehicle_id INT REFERENCES dim_vehicles(vehicle_id),
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    speed_kmh NUMERIC(5, 2),
    gps_timestamp TIMESTAMP NOT NULL
);