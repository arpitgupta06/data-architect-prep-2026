"""Order simulator: plays the "orders application" by writing realistic changes into Postgres.

Debezium turns every committed change into a Kafka event, so this produces all op types:
  c  new order + lines, new customers
  u  status moves placed -> paid -> shipped (or cancelled), customer balance changes
  d  an order line removed

Usage (from cdc/simulator):
  pip install -r requirements.txt
  python order_simulator.py                    # ~2 events/sec until Ctrl-C
  python order_simulator.py --rate 10 --count 200 --seed 42
Connection: reads cdc/.env (POSTGRES_ADMIN_USER / POSTGRES_ADMIN_PASSWORD); override with PG* env vars.
"""
import argparse
import os
import random
import time
from pathlib import Path

import psycopg2

NEXT_STATUS = {"placed": "paid", "paid": "shipped"}


def load_env():
    f = Path(__file__).resolve().parent.parent / ".env"
    env = {}
    if f.exists():
        for line in f.read_text().splitlines():
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                k, v = line.split("=", 1)
                env[k.strip()] = v.strip()
    return env


def connect():
    env = load_env()
    return psycopg2.connect(
        host=os.getenv("PGHOST", "localhost"),
        port=os.getenv("PGPORT", "5432"),
        dbname=os.getenv("PGDATABASE", "sales"),
        user=os.getenv("PGUSER", env.get("POSTGRES_ADMIN_USER", "sales_admin")),
        password=os.getenv("PGPASSWORD", env.get("POSTGRES_ADMIN_PASSWORD", "")),
    )


class Simulator:
    def __init__(self, conn, rng):
        self.conn, self.rng = conn, rng
        with conn, conn.cursor() as cur:
            cur.execute("select setseed(%s)", (rng.random(),))  # make order by random() seed-driven too
            cur.execute("select 1 from information_schema.columns "
                        "where table_schema='sales' and table_name='orders' and column_name='channel'")
            self.has_channel = cur.fetchone() is not None

    # Each action is one transaction = one atomic group of change events.
    def new_customer(self, cur):
        cur.execute("select coalesce(max(customer_id),0)+1 from sales.customers")
        cid = cur.fetchone()[0]
        cur.execute("insert into sales.customers (customer_id,name,segment,account_bal) values (%s,%s,%s,%s)",
                    (cid, f"Customer#{cid:09d}",
                     self.rng.choice(["BUILDING", "AUTOMOBILE", "MACHINERY", "HOUSEHOLD"]),
                     round(self.rng.uniform(-500, 9000), 2)))
        return f"c customer {cid}"

    def new_order(self, cur):
        cur.execute("select customer_id from sales.customers order by random() limit 1")
        cid = cur.fetchone()[0]
        cur.execute("select coalesce(max(order_id),1000)+1 from sales.orders")
        oid = cur.fetchone()[0]
        if self.has_channel:
            cur.execute("insert into sales.orders (order_id,customer_id,status,order_date,channel) "
                        "values (%s,%s,'placed',current_date,%s)",
                        (oid, cid, self.rng.choice(["web", "mobile", "partner"])))
        else:
            cur.execute("insert into sales.orders (order_id,customer_id,status,order_date) "
                        "values (%s,%s,'placed',current_date)", (oid, cid))
        n = self.rng.randint(1, 4)
        for ln in range(1, n + 1):
            cur.execute("insert into sales.order_lines values (%s,%s,%s,%s,%s,%s)",
                        (oid, ln, self.rng.randint(1, 200000), self.rng.randint(1, 50),
                         round(self.rng.uniform(5, 2500), 2), self.rng.choice([0, 0, 0.02, 0.05, 0.1])))
        return f"c order {oid} ({n} lines)"

    def advance_order(self, cur):
        cur.execute("select order_id,status from sales.orders where status in ('placed','paid') "
                    "order by random() limit 1")
        row = cur.fetchone()
        if not row:
            return None
        oid, status = row
        # ~10% of open orders get cancelled instead of moving forward
        new = "cancelled" if self.rng.random() < 0.1 else NEXT_STATUS[status]
        cur.execute("update sales.orders set status=%s, updated_at=now() where order_id=%s", (new, oid))
        return f"u order {oid} {status}->{new}"

    def change_balance(self, cur):
        cur.execute("select customer_id from sales.customers order by random() limit 1")
        cid = cur.fetchone()[0]
        cur.execute("update sales.customers set account_bal=account_bal+%s, updated_at=now() "
                    "where customer_id=%s", (round(self.rng.uniform(-300, 300), 2), cid))
        return f"u customer {cid} balance"

    def drop_line(self, cur):
        cur.execute("select order_id, line_number from sales.order_lines l "
                    "join sales.orders o using (order_id) "
                    "where o.status = 'placed' "
                    "and (select count(*) from sales.order_lines where order_id = l.order_id) > 1 "
                    "order by random() limit 1")
        row = cur.fetchone()
        if not row:
            return None
        cur.execute("delete from sales.order_lines where order_id=%s and line_number=%s", row)
        return f"d order {row[0]} line {row[1]}"

    def step(self):
        actions = [(self.new_order, 40), (self.advance_order, 35), (self.change_balance, 12),
                   (self.drop_line, 8), (self.new_customer, 5)]
        fn = self.rng.choices([a for a, _ in actions], [w for _, w in actions])[0]
        with self.conn, self.conn.cursor() as cur:   # commits on exit, rolls back on error
            msg = fn(cur)
        return msg


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--rate", type=float, default=2.0, help="actions per second (default 2)")
    ap.add_argument("--count", type=int, default=0, help="stop after N actions (default: run until Ctrl-C)")
    ap.add_argument("--seed", type=int, help="random seed for reproducible runs")
    a = ap.parse_args()

    sim = Simulator(connect(), random.Random(a.seed))
    print(f"simulating at ~{a.rate}/s (channel column: {sim.has_channel}); Ctrl-C to stop")
    done = 0
    try:
        while not a.count or done < a.count:
            msg = sim.step()
            if msg:
                done += 1
                print(f"[{done}] {msg}")
            time.sleep(1 / a.rate)
    except KeyboardInterrupt:
        pass
    print(f"stopped after {done} actions")


if __name__ == "__main__":
    main()
