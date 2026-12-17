import os
import psycopg2
from dotenv import load_dotenv

load_dotenv()

DB_NAME = os.getenv("POSTGRES_DB")
DB_USER = os.getenv("POSTGRES_USER")
DB_PASS = os.getenv("POSTGRES_PASSWORD")

def run_etl():
    conn = psycopg2.connect(
        host="localhost",
        database=DB_NAME,
        user=DB_USER,
        password=DB_PASS,
        port="5432"
    )
    cur = conn.cursor()

    print("1. Aktualizacja wymiaru linii (dim_lines)...")
    cur.execute("""
        INSERT INTO dim_lines (line_number, vehicle_type)
        SELECT DISTINCT line_number, vehicle_type
        FROM staging_raw_positions
        WHERE line_number IS NOT NULL
        ON CONFLICT (line_number) DO NOTHING;
    """)

    print("2. Aktualizacja wymiaru pojazdów (dim_vehicles)...")
    cur.execute("""
        INSERT INTO dim_vehicles (vehicle_number, brigade)
        SELECT DISTINCT ON (vehicle_number) vehicle_number, brigade
        FROM staging_raw_positions
        WHERE vehicle_number IS NOT NULL
        ON CONFLICT (vehicle_number) DO UPDATE SET brigade = EXCLUDED.brigade;
    """)

    print("3. Czyszczenie danych, obliczanie prędkości (LAG + Haversine) i ładowanie do fact_positions...")
    cur.execute("""
        WITH deduplicated AS (
            -- Usuwamy identyczne odczyty tego samego pojazdu w tym samym czasie
            SELECT DISTINCT ON (vehicle_number, gps_timestamp)
                line_number,
                vehicle_number,
                latitude,
                longitude,
                gps_timestamp
            FROM staging_raw_positions
            WHERE latitude BETWEEN 52.05 AND 52.40   -- Granice geograficzne Warszawy
              AND longitude BETWEEN 20.80 AND 21.30
        ),
        with_prev AS (
            -- Pobieramy poprzednią pozycję i czas tego samego pojazdu
            SELECT
                line_number,
                vehicle_number,
                latitude,
                longitude,
                gps_timestamp,
                LAG(latitude) OVER (PARTITION BY vehicle_number ORDER BY gps_timestamp) AS prev_lat,
                LAG(longitude) OVER (PARTITION BY vehicle_number ORDER BY gps_timestamp) AS prev_lon,
                LAG(gps_timestamp) OVER (PARTITION BY vehicle_number ORDER BY gps_timestamp) AS prev_ts
            FROM deduplicated
        ),
        calculated_speed AS (
            SELECT
                line_number,
                vehicle_number,
                latitude,
                longitude,
                gps_timestamp,
                CASE
                    WHEN prev_ts IS NULL OR EXTRACT(EPOCH FROM (gps_timestamp - prev_ts)) <= 0 THEN 0
                    ELSE ROUND(
                        (
                            -- Wzór Haversine'a (odległość w km) / czas w godzinach
                            (6371 * acos(
                                LEAST(1.0, GREATEST(-1.0,
                                    cos(radians(prev_lat)) * cos(radians(latitude)) *
                                    cos(radians(longitude) - radians(prev_lon)) +
                                    sin(radians(prev_lat)) * sin(radians(latitude))
                                ))
                            )) / (EXTRACT(EPOCH FROM (gps_timestamp - prev_ts)) / 3600.0)
                        )::numeric, 2
                    )
                END AS speed_kmh
            FROM with_prev
        )
        INSERT INTO fact_positions (line_id, vehicle_id, latitude, longitude, speed_kmh, gps_timestamp)
        SELECT
            l.line_id,
            v.vehicle_id,
            c.latitude,
            c.longitude,
            c.speed_kmh,
            c.gps_timestamp
        FROM calculated_speed c
        JOIN dim_lines l ON c.line_number = l.line_number
        JOIN dim_vehicles v ON c.vehicle_number = v.vehicle_number
        WHERE c.speed_kmh <= 110; -- Odrzucamy błędy GPS (nierealne prędkości > 110 km/h)
    """)

    inserted_rows = cur.rowcount
    conn.commit()
    cur.close()
    conn.close()
    print(f"Sukces! Załadowano {inserted_rows} czystych rekordów z wyliczoną prędkością do fact_positions.")

if __name__ == "__main__":
    run_etl()