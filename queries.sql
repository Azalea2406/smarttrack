-- name: Stuck paid orders
SELECT o.order_id, o.customer_id, o.order_date, o.total_amount
FROM orders o LEFT JOIN shipments s ON s.order_id = o.order_id
WHERE o.status = 'PAID' AND s.shipment_id IS NULL
  AND o.order_date < NOW() - INTERVAL '48 hours';

-- name: Possible duplicate charges
SELECT a.order_id, b.order_id AS matches_order_id, a.customer_id, a.total_amount
FROM orders a JOIN orders b
  ON b.customer_id = a.customer_id AND b.total_amount = a.total_amount
 AND b.order_id <> a.order_id
 AND b.order_date BETWEEN a.order_date - INTERVAL '5 minutes' AND a.order_date + INTERVAL '5 minutes';

-- name: Delivered but shipment disagrees
SELECT o.order_id, o.status, s.ship_status, s.error_code, s.updated_at
FROM orders o JOIN shipments s ON s.order_id = o.order_id
WHERE o.status = 'DELIVERED' AND s.ship_status IN ('IN_TRANSIT','EXCEPTION');

-- name: Regional delay spike
SELECT c.region, s.error_code, COUNT(*) AS delayed_shipments
FROM shipments s JOIN orders o USING (order_id) JOIN customers c USING (customer_id)
WHERE s.ship_status IN ('DELAYED','EXCEPTION')
GROUP BY c.region, s.error_code
ORDER BY delayed_shipments DESC;

-- name: Label created, never picked up
SELECT order_id, carrier, error_code, updated_at FROM shipments
WHERE ship_status = 'LABEL_CREATED' AND updated_at < NOW() - INTERVAL '72 hours';

-- name: Cancelled order still shipping
SELECT o.order_id, s.carrier, s.ship_status
FROM orders o JOIN shipments s USING (order_id)
WHERE o.status = 'CANCELLED' AND s.ship_status <> 'CANCELLED';
