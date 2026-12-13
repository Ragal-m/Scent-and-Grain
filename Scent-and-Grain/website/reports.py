REPORTS = {
    "sales": ("Daily sales", """
SELECT DATE(p.paid_at) AS sales_date, COUNT(*) AS paid_orders,
       SUM(p.amount_paid + o.discount_amount - o.shipping_fee) AS gross_sales_egp,
       SUM(o.shipping_fee) AS shipping_egp,
       SUM(o.discount_amount) AS discounts_egp, SUM(p.amount_paid) AS net_sales_egp
FROM payment AS p
JOIN customer_order AS o ON o.order_id = p.order_id
WHERE o.fulfillment_status <> 'Cancelled'
GROUP BY DATE(p.paid_at)
ORDER BY sales_date;
"""),
    "customers": ("Top customers", """
SELECT c.customer_id, c.full_name, COUNT(*) AS paid_orders, SUM(p.amount_paid) AS paid_egp
FROM customer AS c
JOIN customer_order AS o ON o.customer_id = c.customer_id
JOIN payment AS p ON p.order_id = o.order_id
WHERE o.fulfillment_status <> 'Cancelled'
GROUP BY c.customer_id, c.full_name
ORDER BY paid_egp DESC, c.customer_id;
"""),
    "products": ("Best sellers", """
SELECT pr.sku, pr.product_name, SUM(d.quantity) AS units_sold
FROM order_detail AS d
JOIN payment AS p ON p.order_id = d.order_id
JOIN customer_order AS o ON o.order_id = d.order_id
JOIN product AS pr ON pr.product_id = d.product_id
WHERE o.fulfillment_status <> 'Cancelled'
GROUP BY pr.product_id, pr.sku, pr.product_name
ORDER BY units_sold DESC, pr.sku;
"""),
    "pending": ("Pending supplier orders", """
SELECT so.supplier_order_id, s.supplier_name, so.ordered_at,
       COUNT(i.product_id) AS product_lines, COALESCE(SUM(i.quantity_ordered), 0) AS units_due
FROM supplier_order AS so
JOIN supplier AS s ON s.supplier_id = so.supplier_id
LEFT JOIN supplier_order_item AS i ON i.supplier_order_id = so.supplier_order_id
WHERE so.received_at IS NULL
GROUP BY so.supplier_order_id, s.supplier_name, so.ordered_at
ORDER BY so.ordered_at, so.supplier_order_id;
"""),
    "promos": ("Promo code usage", """
SELECT pc.code, COUNT(p.order_id) AS redemptions,
       SUM(CASE WHEN p.order_id IS NOT NULL THEN o.discount_amount ELSE 0 END) AS discounts_egp
FROM promo_code AS pc
LEFT JOIN customer_order AS o ON o.promo_code_id = pc.promo_code_id AND o.fulfillment_status <> 'Cancelled'
LEFT JOIN payment AS p ON p.order_id = o.order_id
GROUP BY pc.promo_code_id, pc.code
ORDER BY redemptions DESC, pc.code;
"""),
}
