import os
import time
from datetime import datetime
import requests
import psycopg2
from google.transit import gtfs_realtime_pb2
from dotenv import load_dotenv

load_dotenv()

DB_NAME = os.getenv("POSTGRES_DB")
DB_USER = os.getenv("POSTGRES_USER")
DB_PASS = os.getenv("POSTGRES_PASSWORD")

# Publiczny strumień GTFS-RT dla Warszawy (bez klucza API)
GTFS_RT_URL = "https://mkuran.pl/gtfs/warsaw/vehicles.pb"

def fetch_and_save():
    response = requests.get(GTFS_RT_URL, timeout=15)
    response.raise_for_status()

    feed = gtfs_realtime_pb2.FeedMessage()
    feed.ParseFromString(response.content)

    rows = []
    for entity in feed.entity:
        if entity.HasField("vehicle"):
            v = entity.vehicle
            line_number = v.trip.route_id or "UNKNOWN"
            vehicle_number = v.vehicle.label or v.vehicle.id or "UNKNOWN"
            brigade = v.vehicle.id if v.vehicle.id else ""
            
            # Rozróżnienie tramwajów (linie 1-79) od autobusów
            vehicle_type = "TRAM" if line_number.isdigit() and int(line_number) < 100 else "BUS"
            
            lat = v.position.latitude
            lon = v.position.longitude
            ts = datetime.fromtimestamp(v.timestamp) if v.timestamp else datetime.now()

            rows.append((line_number, vehicle_number, brigade, vehicle_type, lat, lon, ts))

    if not rows:
        print("Brak danych w paczce GTFS-RT.")
        return

    conn = psycopg2.connect(
        host="localhost",
        database=DB_NAME,
        user=DB_USER,
        password=DB_PASS,
        port="5432"
    )
    cur = conn.cursor()

    insert_query = """
        INSERT INTO staging_raw_positions 
        (line_number, vehicle_number, brigade, vehicle_type, latitude, longitude, gps_timestamp)
        VALUES (%s, %s, %s, %s, %s, %s, %s)
    """

    cur.executemany(insert_query, rows)
    conn.commit()
    cur.close()
    conn.close()
    print(f"Zapisano {len(rows)} rekordów GPS do bazy!")

if __name__ == "__main__":
    print("Start pobierania danych GTFS-RT Warszawa... (Ctrl+C aby zatrzymać)")
    while True:
        try:
            fetch_and_save()
        except Exception as e:
            print(f"Wystąpił błąd: {e}")
        time.sleep(15)