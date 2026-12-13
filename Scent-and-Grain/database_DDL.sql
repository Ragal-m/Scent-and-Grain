DROP DATABASE IF EXISTS scent_and_grain;
CREATE DATABASE scent_and_grain;
USE scent_and_grain;

CREATE TABLE customer (
    customer_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(120) NOT NULL CHECK (TRIM(full_name) <> ''),
    email VARCHAR(254) NOT NULL UNIQUE CHECK (email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$'),
    password_hash VARCHAR(255) NOT NULL CHECK (TRIM(password_hash) <> '')
);
CREATE TABLE admin (
    removed_at DATETIME NULL,
    admin_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(120) NOT NULL CHECK (TRIM(full_name) <> ''),
    email VARCHAR(254) NOT NULL UNIQUE CHECK (email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$'),
    password_hash VARCHAR(255) NOT NULL CHECK (TRIM(password_hash) <> ''),
    staff_role ENUM('admin','manager') NOT NULL CHECK (staff_role IN ('admin','manager')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE CHECK (is_active IN (0,1))
);
CREATE TABLE category (
    category_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    category_name VARCHAR(80) NOT NULL UNIQUE CHECK (TRIM(category_name) <> '' )
);
CREATE TABLE supplier (
    supplier_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    supplier_name VARCHAR(150) NOT NULL CHECK (TRIM(supplier_name) <> ''),
    contact_email VARCHAR(254) CHECK (contact_email IS NULL OR (TRIM(contact_email) <> '' AND contact_email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$')),
    contact_phone VARCHAR(30) CHECK (contact_phone IS NULL OR contact_phone REGEXP '^[+]?[0-9][0-9 ()-]{5,24}$')
);
CREATE TABLE promo_code (
    removed_at DATETIME NULL,
    promo_code_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(40) NOT NULL UNIQUE CHECK (TRIM(code) <> '' ),
    discount_percent DECIMAL(5,2) NOT NULL CHECK (discount_percent > 0 AND discount_percent <= 100),
    starts_at DATETIME NOT NULL,
    ends_at DATETIME,
    is_active BOOLEAN NOT NULL DEFAULT TRUE CHECK (is_active IN (0,1)),
    CHECK (ends_at IS NULL OR ends_at > starts_at)
);
CREATE TABLE product (
    removed_at DATETIME NULL,
    product_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    category_id INT UNSIGNED NOT NULL,
    supplier_id INT UNSIGNED NOT NULL,
    sku VARCHAR(60) NOT NULL UNIQUE CHECK (TRIM(sku) <> ''),
    product_name VARCHAR(160) NOT NULL CHECK (TRIM(product_name) <> ''),
    audience VARCHAR(10) NOT NULL CHECK (CAST(audience AS BINARY) IN ('Men','Women','Unisex')),
    current_price DECIMAL(12,2) NOT NULL CHECK (current_price > 0),
    stock_quantity INT UNSIGNED NOT NULL DEFAULT 0,
    reorder_level INT UNSIGNED NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE CHECK (is_active IN (0,1)),
    FOREIGN KEY (category_id) REFERENCES category(category_id),
    FOREIGN KEY (supplier_id) REFERENCES supplier(supplier_id)
);
CREATE TABLE active_cart (
    cart_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    customer_id INT UNSIGNED NOT NULL UNIQUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (customer_id) REFERENCES customer(customer_id) ON DELETE CASCADE
);
CREATE TABLE cart_item (
    cart_id INT UNSIGNED NOT NULL,
    product_id INT UNSIGNED NOT NULL,
    quantity INT UNSIGNED NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (cart_id, product_id),
    FOREIGN KEY (cart_id) REFERENCES active_cart(cart_id) ON DELETE CASCADE,
    FOREIGN KEY (product_id) REFERENCES product(product_id)
);
CREATE TABLE customer_order (
    order_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    customer_id INT UNSIGNED NOT NULL,
    promo_code_id INT UNSIGNED,
    shipping_recipient VARCHAR(120) NOT NULL CHECK (TRIM(shipping_recipient) <> ''),
    shipping_phone VARCHAR(30) NOT NULL CHECK (shipping_phone REGEXP '^[+]?[0-9][0-9 ()-]{5,24}$'),
    shipping_address_line VARCHAR(255) NOT NULL CHECK (TRIM(shipping_address_line) <> ''),
    shipping_city VARCHAR(100) NOT NULL CHECK (TRIM(shipping_city) <> ''),
    shipping_postal_code VARCHAR(20),
    ordered_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    discount_amount DECIMAL(18,2) NOT NULL DEFAULT 0 CHECK (discount_amount >= 0),
    shipping_fee DECIMAL(12,2) NOT NULL DEFAULT 0 CHECK (shipping_fee >= 0),
    fulfillment_status VARCHAR(12) NOT NULL DEFAULT 'Processing' CHECK (CAST(fulfillment_status AS BINARY) IN ('Processing','Shipped','Delivered','Cancelled')),
    CHECK (promo_code_id IS NOT NULL OR discount_amount = 0),
    FOREIGN KEY (customer_id) REFERENCES customer(customer_id),
    FOREIGN KEY (promo_code_id) REFERENCES promo_code(promo_code_id)
);
CREATE TABLE order_detail (
    order_id INT UNSIGNED NOT NULL,
    product_id INT UNSIGNED NOT NULL,
    quantity INT UNSIGNED NOT NULL CHECK (quantity > 0),
    unit_price_paid DECIMAL(12,2) NOT NULL CHECK (unit_price_paid >= 0),
    PRIMARY KEY (order_id, product_id),
    FOREIGN KEY (order_id) REFERENCES customer_order(order_id),
    FOREIGN KEY (product_id) REFERENCES product(product_id)
);
CREATE TABLE payment (
    order_id INT UNSIGNED PRIMARY KEY,
    payment_reference VARCHAR(120) COLLATE utf8mb4_bin NOT NULL UNIQUE CHECK (TRIM(payment_reference) <> ''),
    method VARCHAR(20) NOT NULL CHECK (method IN ('card','cash')),
    amount_paid DECIMAL(18,2) NOT NULL CHECK (amount_paid >= 0),
    paid_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (order_id) REFERENCES customer_order(order_id)
);
CREATE TABLE supplier_order (
    supplier_order_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    supplier_id INT UNSIGNED NOT NULL,
    admin_id INT UNSIGNED NOT NULL,
    ordered_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    received_at DATETIME,
    CHECK (received_at IS NULL OR received_at >= ordered_at),
    FOREIGN KEY (supplier_id) REFERENCES supplier(supplier_id),
    FOREIGN KEY (admin_id) REFERENCES admin(admin_id)
);
CREATE TABLE supplier_order_item (
    supplier_order_id INT UNSIGNED NOT NULL,
    product_id INT UNSIGNED NOT NULL,
    quantity_ordered INT UNSIGNED NOT NULL CHECK (quantity_ordered > 0),
    PRIMARY KEY (supplier_order_id, product_id),
    FOREIGN KEY (supplier_order_id) REFERENCES supplier_order(supplier_order_id),
    FOREIGN KEY (product_id) REFERENCES product(product_id)
);

ALTER TABLE customer ADD CONSTRAINT customer_real_name CHECK (full_name REGEXP '[[:alpha:]]' AND full_name NOT REGEXP '[[:digit:]]');
ALTER TABLE admin ADD CONSTRAINT staff_real_name CHECK (full_name REGEXP '[[:alpha:]]' AND full_name NOT REGEXP '[[:digit:]]');
ALTER TABLE supplier ADD CONSTRAINT supplier_has_letter CHECK (supplier_name REGEXP '[[:alpha:]]');
ALTER TABLE supplier ADD CONSTRAINT supplier_mobile CHECK (contact_phone IS NULL OR (CHAR_LENGTH(contact_phone)=11 AND contact_phone REGEXP '^01[0-9]{9}$'));
ALTER TABLE category ADD CONSTRAINT category_has_letter CHECK (category_name REGEXP '[[:alpha:]]');
ALTER TABLE product ADD CONSTRAINT product_has_letter CHECK (product_name REGEXP '[[:alpha:]]');
ALTER TABLE promo_code ADD CONSTRAINT promo_has_letter CHECK (code NOT REGEXP '[^A-Za-z0-9]' AND code REGEXP '[A-Za-z]');
ALTER TABLE customer_order ADD CONSTRAINT recipient_name CHECK (shipping_recipient REGEXP '[[:alpha:]]' AND shipping_recipient NOT REGEXP '[[:digit:]]');
ALTER TABLE customer_order ADD CONSTRAINT city_name CHECK (shipping_city REGEXP '[[:alpha:]]' AND shipping_city NOT REGEXP '[[:digit:]]');
ALTER TABLE customer_order ADD CONSTRAINT delivery_mobile CHECK (CHAR_LENGTH(shipping_phone)=11 AND shipping_phone REGEXP '^01[0-9]{9}$');
ALTER TABLE customer_order ADD CONSTRAINT numeric_postal CHECK (shipping_postal_code IS NULL OR (shipping_postal_code <> '' AND shipping_postal_code NOT REGEXP '[^0-9]'));

DELIMITER $$
CREATE TRIGGER customer_promo_limit BEFORE INSERT ON customer_order FOR EACH ROW
BEGIN
    DECLARE uses_so_far INT DEFAULT 0;
    IF NEW.promo_code_id IS NOT NULL THEN
        SELECT COUNT(*) INTO uses_so_far
          FROM customer_order o JOIN payment p USING(order_id)
         WHERE o.customer_id=NEW.customer_id AND o.promo_code_id=NEW.promo_code_id AND o.fulfillment_status <> 'Cancelled';
        IF uses_so_far >= 2 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'You have already used this promo code twice.';
        END IF;
    END IF;
END$$


CREATE PROCEDURE validate_supply_line(IN p_order INT UNSIGNED, IN p_product INT UNSIGNED)
BEGIN
    DECLARE v_supplier, v_product_supplier INT UNSIGNED;
    DECLARE v_received DATETIME;
    SELECT supplier_id, received_at INTO v_supplier, v_received
      FROM supplier_order WHERE supplier_order_id = p_order FOR SHARE;
    SELECT supplier_id INTO v_product_supplier
      FROM product WHERE product_id = p_product FOR SHARE;
    IF v_supplier IS NULL OR v_product_supplier IS NULL OR v_supplier <> v_product_supplier THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Product must belong to the order supplier';
    END IF;
    IF v_received IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Received delivery lines are final';
    END IF;
END$$

CREATE TRIGGER supply_line_insert BEFORE INSERT ON supplier_order_item FOR EACH ROW
BEGIN
    CALL validate_supply_line(NEW.supplier_order_id, NEW.product_id);
END$$
CREATE TRIGGER supply_line_update BEFORE UPDATE ON supplier_order_item FOR EACH ROW
BEGIN
    IF OLD.supplier_order_id <> NEW.supplier_order_id OR OLD.product_id <> NEW.product_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Remove and re-add a pending line to change its keys';
    END IF;
    CALL validate_supply_line(NEW.supplier_order_id, NEW.product_id);
END$$
CREATE TRIGGER supply_line_delete BEFORE DELETE ON supplier_order_item FOR EACH ROW
BEGIN
    CALL validate_supply_line(OLD.supplier_order_id, OLD.product_id);
END$$

CREATE TRIGGER product_supplier_change BEFORE UPDATE ON product FOR EACH ROW
BEGIN
    DECLARE v_line INT UNSIGNED;
    IF NEW.supplier_id <> OLD.supplier_id THEN
        SELECT supplier_order_id INTO v_line FROM supplier_order_item
          WHERE product_id = OLD.product_id LIMIT 1 FOR SHARE;
        IF v_line IS NOT NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Supplier change would invalidate a purchase line';
        END IF;
    END IF;
END$$
CREATE TRIGGER supplier_order_insert BEFORE INSERT ON supplier_order FOR EACH ROW
BEGIN
    IF NEW.received_at IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Create supplier orders as pending';
    END IF;
END$$
CREATE TRIGGER supplier_order_update BEFORE UPDATE ON supplier_order FOR EACH ROW
BEGIN
    DECLARE v_line INT UNSIGNED;
    IF OLD.received_at IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A received supplier order is final';
    END IF;
    IF OLD.supplier_id <> NEW.supplier_id OR NEW.received_at IS NOT NULL THEN
        SELECT product_id INTO v_line FROM supplier_order_item
          WHERE supplier_order_id = OLD.supplier_order_id LIMIT 1 FOR SHARE;
        IF OLD.supplier_id <> NEW.supplier_id AND v_line IS NOT NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot change supplier on an order with lines';
        END IF;
        IF NEW.received_at IS NOT NULL AND v_line IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot receive an empty delivery';
        END IF;
    END IF;
END$$
CREATE TRIGGER supplier_order_receive AFTER UPDATE ON supplier_order FOR EACH ROW
BEGIN
    IF OLD.received_at IS NULL AND NEW.received_at IS NOT NULL THEN
        UPDATE product AS p JOIN supplier_order_item AS i ON i.product_id = p.product_id
           SET p.stock_quantity = p.stock_quantity + i.quantity_ordered
         WHERE i.supplier_order_id = NEW.supplier_order_id;
    END IF;
END$$

CREATE PROCEDURE receive_delivery(IN p_order INT UNSIGNED)
BEGIN
    DECLARE v_id INT UNSIGNED;
    DECLARE v_received DATETIME;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT supplier_order_id, received_at INTO v_id, v_received
      FROM supplier_order WHERE supplier_order_id = p_order FOR UPDATE;
    IF v_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Unknown supplier order';
    END IF;
    IF v_received IS NULL THEN
        UPDATE supplier_order SET received_at = CURRENT_TIMESTAMP WHERE supplier_order_id = p_order;
    END IF;
    COMMIT;
END$$

CREATE PROCEDURE cancel_order(IN p_order INT UNSIGNED)
BEGIN
    DECLARE v_status VARCHAR(12);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT o.fulfillment_status INTO v_status
      FROM customer_order o JOIN payment p USING(order_id)
     WHERE o.order_id = p_order FOR UPDATE;
    IF v_status IS NULL OR v_status <> 'Processing' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only processing orders can be cancelled.';
    END IF;
    UPDATE customer_order SET fulfillment_status = 'Cancelled' WHERE order_id = p_order;
    UPDATE product p JOIN order_detail d USING(product_id)
       SET p.stock_quantity = p.stock_quantity + d.quantity
     WHERE d.order_id = p_order;
    COMMIT;
END$$

CREATE PROCEDURE checkout(
    IN p_customer INT UNSIGNED, IN p_code VARCHAR(40),
    IN p_payment_reference VARCHAR(120), IN p_amount_paid DECIMAL(18,2),
    IN p_payment_method VARCHAR(20), IN p_recipient VARCHAR(120), IN p_phone VARCHAR(30),
    IN p_address_line VARCHAR(255), IN p_city VARCHAR(100), IN p_postal_code VARCHAR(20),
    OUT p_order INT UNSIGNED
)
checkout_body: BEGIN
    DECLARE v_cart, v_customer, v_promo INT UNSIGNED;
    DECLARE v_old_customer INT UNSIGNED;
    DECLARE v_old_amount DECIMAL(18,2);
    DECLARE v_old_method VARCHAR(20);
    DECLARE v_shipping DECIMAL(12,2) DEFAULT 100.00;
    DECLARE v_percent DECIMAL(5,2) DEFAULT 0;
    DECLARE v_subtotal, v_discount DECIMAL(18,2) DEFAULT 0;
    DECLARE v_lines INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET p_order = NULL;
    START TRANSACTION;
    IF p_amount_paid IS NULL OR p_amount_paid < 0 OR
       NULLIF(TRIM(p_payment_reference), '') IS NULL OR
       p_payment_method IS NULL OR p_payment_method NOT IN ('card','cash') OR
       NULLIF(TRIM(p_recipient), '') IS NULL OR
       p_phone IS NULL OR p_phone NOT REGEXP '^01[0-9]{9}$' OR
       NULLIF(TRIM(p_address_line), '') IS NULL OR NULLIF(TRIM(p_city), '') IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Payment method and complete shipping details are required';
    END IF;
    SELECT customer_id INTO v_customer FROM customer WHERE customer_id = p_customer FOR UPDATE;
    IF v_customer IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Unknown customer';
    END IF;
    SELECT o.order_id, o.customer_id, p.amount_paid, p.method INTO p_order, v_old_customer, v_old_amount, v_old_method
      FROM payment p JOIN customer_order o ON o.order_id = p.order_id
     WHERE p.payment_reference = p_payment_reference;
    IF p_order IS NOT NULL THEN
        IF v_old_customer <> p_customer OR v_old_amount <> p_amount_paid OR v_old_method <> p_payment_method THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Conflicting payment reference';
        END IF;
        COMMIT;
        LEAVE checkout_body;
    END IF;
    SELECT cart_id INTO v_cart FROM active_cart WHERE customer_id = p_customer FOR UPDATE;
    IF v_cart IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No active cart';
    END IF;
    IF NULLIF(TRIM(p_code), '') IS NOT NULL THEN
        SELECT promo_code_id, discount_percent INTO v_promo, v_percent FROM promo_code
         WHERE code = TRIM(p_code) AND is_active = 1 AND starts_at <= CURRENT_TIMESTAMP
           AND (ends_at IS NULL OR ends_at > CURRENT_TIMESTAMP) FOR SHARE;
        IF v_promo IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid or expired promo code';
        END IF;
    END IF;
    INSERT INTO customer_order(customer_id, promo_code_id, shipping_recipient,
        shipping_phone, shipping_address_line, shipping_city, shipping_postal_code)
        VALUES (p_customer, v_promo, TRIM(p_recipient), TRIM(p_phone),
            TRIM(p_address_line), TRIM(p_city), NULLIF(TRIM(p_postal_code), ''));
    SET p_order = LAST_INSERT_ID();
    BEGIN
        DECLARE v_done BOOLEAN DEFAULT FALSE;
        DECLARE v_product, v_qty, v_stock INT UNSIGNED;
        DECLARE v_price DECIMAL(12,2);
        DECLARE v_active BOOLEAN;
        DECLARE items CURSOR FOR
            SELECT i.product_id, i.quantity, p.stock_quantity, p.current_price, p.is_active
              FROM cart_item i JOIN product p ON p.product_id = i.product_id
             WHERE i.cart_id = v_cart ORDER BY i.product_id FOR UPDATE;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
        OPEN items;
        item_loop: LOOP
            FETCH items INTO v_product, v_qty, v_stock, v_price, v_active;
            IF v_done THEN LEAVE item_loop; END IF;
            IF NOT v_active OR v_stock < v_qty THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Product unavailable or insufficient stock';
            END IF;
            INSERT INTO order_detail(order_id, product_id, quantity, unit_price_paid)
                VALUES (p_order, v_product, v_qty, v_price);
            UPDATE product SET stock_quantity = stock_quantity - v_qty WHERE product_id = v_product;
            SET v_subtotal = v_subtotal + v_qty * v_price, v_lines = v_lines + 1;
        END LOOP;
        CLOSE items;
    END;
    IF v_lines = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cart is empty';
    END IF;
    SET v_discount = ROUND(v_subtotal * v_percent / 100, 2);
    IF v_subtotal - v_discount + v_shipping <> p_amount_paid THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Paid amount differs from checkout total';
    END IF;
    UPDATE customer_order SET discount_amount = v_discount, shipping_fee = v_shipping WHERE order_id = p_order;
    INSERT INTO payment(order_id, payment_reference, method, amount_paid)
        VALUES (p_order, p_payment_reference, p_payment_method, p_amount_paid);
    DELETE FROM cart_item WHERE cart_id = v_cart;
    COMMIT;
END$$
DELIMITER ;
