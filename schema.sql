DROP TABLE IF EXISTS support_tickets, shipments, orders, customers;
CREATE TABLE customers (customer_id INT PRIMARY KEY, name TEXT NOT NULL, email TEXT UNIQUE NOT NULL, region TEXT NOT NULL);
CREATE TABLE orders (order_id INT PRIMARY KEY, customer_id INT NOT NULL REFERENCES customers,
  order_date TIMESTAMP NOT NULL, status TEXT NOT NULL, total_amount NUMERIC(10,2) NOT NULL);
CREATE TABLE shipments (shipment_id INT PRIMARY KEY, order_id INT NOT NULL REFERENCES orders,
  carrier TEXT, ship_status TEXT NOT NULL, updated_at TIMESTAMP NOT NULL, error_code TEXT);
CREATE TABLE support_tickets (ticket_id SERIAL PRIMARY KEY, order_id INT NOT NULL REFERENCES orders,
  issue_summary TEXT NOT NULL, priority TEXT NOT NULL CHECK (priority IN ('LOW','MEDIUM','HIGH')),
  status TEXT NOT NULL CHECK (status IN ('OPEN','IN_PROGRESS','RESOLVED')), resolution_notes TEXT DEFAULT '');
CREATE INDEX ON orders (customer_id, order_date);
CREATE INDEX ON shipments (order_id);

INSERT INTO customers VALUES
 (1,'Asha Rao','asha@example.com','APAC'), (2,'Ben Carter','ben@example.com','NA'),
 (3,'Clara Weiss','clara@example.com','EMEA'), (4,'Diego Lima','diego@example.com','LATAM'),
 (5,'Mei Tan','mei@example.com','APAC');

-- Dates are relative to NOW() so the seeded bugs never go stale
INSERT INTO orders
SELECT id, cust, NOW()::timestamp - age::interval, st, amt FROM (VALUES
 (1001,1,'5 days','PAID',250.00),        -- bug: no shipment
 (1002,2,'4 days','PAID',89.99),         -- bug: no shipment
 (1003,3,'3 days','PAID',120.00),        -- bug: duplicate
 (1004,3,'2 days 23 hours 58 minutes','PAID',120.00),
 (1005,4,'8 days','DELIVERED',560.00),   -- bug: still in transit
 (1006,2,'9 days','DELIVERED',42.50),    -- bug: exception
 (1007,1,'6 days','SHIPPED',310.00),     -- APAC customs spike
 (1008,5,'6 days','SHIPPED',99.00),
 (1009,5,'7 days','SHIPPED',475.00),
 (1010,4,'5 days','CANCELLED',65.00),    -- bug: cancelled but moving
 (1011,3,'6 days','PAID',700.00),        -- bug: label never picked up
 (1012,2,'10 days','DELIVERED',150.00),  -- healthy
 (1013,1,'2 hours','PAID',30.00)         -- healthy: too new to be stuck
) AS v(id,cust,age,st,amt);

INSERT INTO shipments
SELECT id, oid, carrier, st, NOW()::timestamp - age::interval, err FROM (VALUES
 (1,1003,'DHL','IN_TRANSIT','1 day',NULL), (2,1004,'DHL','IN_TRANSIT','1 day',NULL),
 (3,1005,'FedEx','IN_TRANSIT','4 days',NULL), (4,1006,'UPS','EXCEPTION','5 days','ERR_BAD_ADDRESS'),
 (5,1007,'DHL','DELAYED','2 days','ERR_CUSTOMS_HOLD'), (6,1008,'DHL','DELAYED','2 days','ERR_CUSTOMS_HOLD'),
 (7,1009,'FedEx','EXCEPTION','1 day','ERR_CUSTOMS_HOLD'), (8,1010,'UPS','IN_TRANSIT','1 day',NULL),
 (9,1011,'UPS','LABEL_CREATED','5 days','ERR_PICKUP_MISSED'), (10,1012,'FedEx','DELIVERED','6 days',NULL)
) AS v(id,oid,carrier,st,age,err);

INSERT INTO support_tickets (order_id,issue_summary,priority,status)
VALUES (1006,'Marked delivered, customer has no parcel','HIGH','OPEN');
