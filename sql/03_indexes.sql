-- 1. Indeks pokrywający (Covering Index) pod zapytania analityczne z filtrem godziny i przedziału czasu
CREATE INDEX idx_fact_positions_rush_hour_covering
ON fact_positions (EXTRACT(HOUR FROM gps_timestamp), gps_timestamp)
INCLUDE (line_id, speed_kmh);

-- 2. Indeks na kluczu obcym pojazdu (przyspiesza analizy per konkretny autobus/tramwaj)
CREATE INDEX idx_fact_positions_vehicle_ts
ON fact_positions (vehicle_id, gps_timestamp DESC);

-- 3. Aktualizacja statystyk planisty zapytań PostgreSQL
ANALYZE fact_positions;