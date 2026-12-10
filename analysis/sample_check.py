"""Reproduce the three NRR logics on the 11 sample rows from the brief.
Run:  pip install duckdb  &&  python analysis/sample_check.py
Expected: finance 0.9253 | assistant logic on Sep dates 1.4194 | my definition 1.0961 (15,400 / 14,050)
"""
import duckdb

c = duckdb.connect()
c.execute("""create table m as select * from (values
('C-1','2025-09-30','self_service',300),('C-1','2026-09-30','self_service',500),
('C-2','2025-09-30','self_service',200),('C-3','2025-09-30','self_service',400),
('C-3','2026-09-30','enterprise',2400),('C-4','2025-09-30','enterprise',3000),
('C-5','2025-09-30','enterprise',10000),('C-5','2026-09-30','enterprise',12500),
('C-6','2025-09-30','self_service',150),('C-6','2026-09-30','self_service',0),
('C-7','2026-09-30','self_service',250)) t(customer_id, month_end, motion, mrr_usd)""")

finance = c.execute("""
with base as (select customer_id, motion, mrr_usd from m where month_end = '2025-09-30'),
latest as (select customer_id, motion, mrr_usd from m where month_end = '2026-09-30')
select sum(coalesce(l.mrr_usd, 0)) / sum(b.mrr_usd)
from base b left join latest l on l.customer_id = b.customer_id and l.motion = b.motion""").fetchone()[0]

# The assistant's logic (inner join, customer only), on September dates because the sample has no October rows
assistant = c.execute("""
select sum(cur.mrr_usd) / sum(prev.mrr_usd)
from m prev join m cur on cur.customer_id = prev.customer_id
where prev.month_end = '2025-09-30' and cur.month_end = '2026-09-30'""").fetchone()[0]

mine = c.execute("""
with cm as (select customer_id, month_end, sum(mrr_usd) mrr from m group by all),
cohort as (select * from cm where month_end = '2025-09-30' and mrr > 0)
select sum(coalesce(e.mrr, 0)) / sum(cohort.mrr)
from cohort left join cm e on e.customer_id = cohort.customer_id and e.month_end = '2026-09-30'""").fetchone()[0]

print(f"finance {finance:.4f} | assistant logic {assistant:.4f} | my definition {mine:.4f}")

# Fan-out demo: a customer with two motions in both years gets 2x2 = 4 joined rows
c.execute("""insert into m values ('C-8','2025-09-30','self_service',100),('C-8','2025-09-30','enterprise',1000),
                                  ('C-8','2026-09-30','self_service',0),('C-8','2026-09-30','enterprise',1000)""")
rows, prev, cur = c.execute("""select count(*), sum(prev.mrr_usd), sum(cur.mrr_usd) from m prev join m cur
    on cur.customer_id = prev.customer_id
    where prev.customer_id = 'C-8' and prev.month_end = '2025-09-30' and cur.month_end = '2026-09-30'""").fetchone()
print(f"fan-out C-8: {rows} joined rows, base counted {prev} (true 1100), end counted {cur} (true 1000)")
