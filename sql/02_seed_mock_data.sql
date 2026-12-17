-- 1. Zabezpieczenie: dodaj przykładowe linie i pojazdy, jeśli baza jest jeszcze pusta
INSERT INTO dim_lines (line_number, vehicle_type) VALUES
    ('509', 'BUS'), ('175', 'BUS'), ('180', 'BUS'), ('116', 'BUS'), ('523', 'BUS'),
    ('1', 'TRAM'), ('9', 'TRAM'), ('17', 'TRAM'), ('24', 'TRAM'), ('33', 'TRAM')
ON CONFLICT (line_number) DO NOTHING;

INSERT INTO dim_vehicles (vehicle_number, brigade) VALUES
    ('8801', '1'), ('8802', '2'), ('8803', '3'), ('5410', '4'), ('5411', '5'),
    ('3101', '1'), ('3102', '2'), ('3205', '3'), ('3206', '4'), ('3207', '5')
ON CONFLICT (vehicle_number) DO NOTHING;

-- 2. Generowanie 3 000 000 realistycznych pomiarów GPS z ostatnich 30 dni
WITH bounds AS (
    SELECT 
        MIN(line_id) AS min_l, MAX(line_id) AS max_l,
        MIN(vehicle_id) AS min_v, MAX(vehicle_id) AS max_v
    FROM dim_lines, dim_vehicles
)
INSERT INTO fact_positions (line_id, vehicle_id, latitude, longitude, speed_kmh, gps_timestamp)
SELECT
    floor(random() * (b.max_l - b.min_l + 1) + b.min_l)::int,
    floor(random() * (b.max_v - b.min_v + 1) + b.min_v)::int,
    52.10 + (random() * 0.25),
    20.85 + (random() * 0.40),
    ROUND((random() * 65)::numeric, 2),
    NOW() - (random() * INTERVAL '30 days')
FROM generate_series(1, 3000000), bounds b;