Markdown
# SQL Query Optimization Benchmark (3,000,000 rows)

## Test Query
Calculating average speed per transit line during morning rush hours (07:00–09:00) over the last 3 days:

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT l.line_number, l.vehicle_type, ROUND(AVG(f.speed_kmh), 2) AS avg_speed, COUNT(*) AS measurements
FROM fact_positions f
JOIN dim_lines l ON f.line_id = l.line_id
WHERE f.gps_timestamp >= NOW() - INTERVAL '3 days'
  AND EXTRACT(HOUR FROM f.gps_timestamp) BETWEEN 7 AND 9
GROUP BY l.line_number, l.vehicle_type
ORDER BY avg_speed ASC
LIMIT 10;
Results Comparison
Metric	Before Optimization (No Indexes)	After Optimization (Covering Index)	Improvement
Scan Type	Parallel Seq Scan (3 workers)	Index Only Scan (Heap Fetches: 0)	Eliminated full table scan
Execution Time	178.58 ms	33.68 ms	5.3x faster
Buffers Read (I/O)	28,099 pages (~220 MB)	1,589 pages (~12.4 MB)	94.3% less I/O
Raw Execution Plans
1. Before Optimization (Parallel Seq Scan)
Plaintext
Limit  (cost=63710.99..63711.01 rows=10 width=156) (actual time=176.485..178.585 rows=1 loops=1)
  Buffers: shared hit=16039 read=12060
  ->  Nested Loop  (cost=0.16..62505.07 rows=645 width=122) (actual time=0.300..168.469 rows=12570 loops=3)
        ->  Parallel Seq Scan on fact_positions f  (cost=0.00..62488.57 rows=645 width=10) (actual time=0.265..165.171 rows=12570 loops=3)
              Filter: ((EXTRACT(hour FROM gps_timestamp) >= '7'::numeric) AND (EXTRACT(hour FROM gps_timestamp) <= '9'::numeric) AND (gps_timestamp >= (now() - '3 days'::interval)))
              Rows Removed by Filter: 988639
              Buffers: shared hit=16012 read=12060
2. After Optimization (Index Only Scan)
Plaintext
Limit  (cost=14806.93..14806.96 rows=10 width=156) (actual time=33.569..33.572 rows=1 loops=1)
  Buffers: shared hit=8 read=1581
  ->  Hash Join  (cost=22.81..14409.89 rows=37691 width=122) (actual time=0.199..26.003 rows=37711 loops=1)
        ->  Index Only Scan using idx_fact_positions_rush_hour_covering on fact_positions f  (cost=0.43..14287.81 rows=37691 width=10) (actual time=0.048..22.195 rows=37711 loops=1)
              Index Cond: (((EXTRACT(hour FROM gps_timestamp)) >= '7'::numeric) AND ((EXTRACT(hour FROM gps_timestamp)) <= '9'::numeric) AND (gps_timestamp >= (now() - '3 days'::interval)))
              Heap Fetches: 0
              Buffers: shared hit=4 read=1581
Execution Time: 33.677 ms
Key Engineering Takeaways
Functional + Composite Covering Index: Because the query filters on EXTRACT(HOUR FROM gps_timestamp), a standard B-tree index on gps_timestamp alone would not be optimal. Creating idx_fact_positions_rush_hour_covering with INCLUDE (line_id, speed_kmh) enabled an Index-Only Scan with Heap Fetches: 0.

Eliminating Parallel Worker Overhead: Without indexes, PostgreSQL had to spawn 2 parallel background workers to scan and filter ~3 million rows (Rows Removed by Filter: 988,639 per worker). With the covering index, a single thread resolved the query in 33.68 ms.