/* 
   Telecom Database – Schema, Indexes, Sample Data, Views
   Author: Emine Cansu Demirhan - Q1105583
   How to run:
     1) CREATE DATABASE telecom_db;
     2) USE telecom_db;
   */

/* 
PART 1 – CORE SCHEMA (DDL) 
*/

/* Recreate a clean database*/
DROP DATABASE IF EXISTS telecom_db;
CREATE DATABASE IF NOT EXISTS telecom_db
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_0900_ai_ci;
USE telecom_db;

/* Customers: one row per person; unique email/phone enforce single identity */
CREATE TABLE customer (
  customer_id   INT AUTO_INCREMENT PRIMARY KEY,
  first_name    VARCHAR(50)  NOT NULL,
  last_name     VARCHAR(50)  NOT NULL,
  email         VARCHAR(100) NOT NULL UNIQUE,
  phone_number  VARCHAR(20)  NOT NULL UNIQUE,
  date_of_birth DATE,
  created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

/* Addresses are separated to avoid repetition and enable M:N (billing/home/etc.) */
CREATE TABLE address (
  address_id  INT AUTO_INCREMENT PRIMARY KEY,
  line1       VARCHAR(100) NOT NULL,
  city        VARCHAR(60)  NOT NULL,
  postal_code VARCHAR(12)  NOT NULL,
  country     VARCHAR(50)  NOT NULL
) ENGINE=InnoDB;

/* Accounts: billing entities owned by customers; a customer may own multiple accounts */
CREATE TABLE account (
  account_id     INT AUTO_INCREMENT PRIMARY KEY,
  customer_id    INT NOT NULL,
  account_number VARCHAR(20) NOT NULL UNIQUE,
  status         VARCHAR(20) NOT NULL,
  created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_account_customer
    FOREIGN KEY (customer_id) REFERENCES customer(customer_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* Plans: catalogue of tariff plans; used by subscriptions */
CREATE TABLE plan (
  plan_id     INT AUTO_INCREMENT PRIMARY KEY,
  plan_name   VARCHAR(50)   NOT NULL UNIQUE,
  monthly_fee DECIMAL(10,2) NOT NULL,
  status      VARCHAR(20)   NOT NULL
) ENGINE=InnoDB;

/* Features: reusable capabilities (e.g., 5G, roaming) linked to plans via M:N */
CREATE TABLE feature (
  feature_id  INT AUTO_INCREMENT PRIMARY KEY,
  code        VARCHAR(30)  NOT NULL UNIQUE,
  description VARCHAR(120) NOT NULL
) ENGINE=InnoDB;

/* Add-ons: optional paid extras attached to subscriptions (M:N over time) */
CREATE TABLE addon (
  addon_id   INT AUTO_INCREMENT PRIMARY KEY,
  addon_name VARCHAR(50)   NOT NULL UNIQUE,
  fee        DECIMAL(10,2) NOT NULL,
  status     VARCHAR(20)   NOT NULL
) ENGINE=InnoDB;

/* Devices: inventory of handsets; linked to subscriptions over time (history) */
CREATE TABLE device (
  device_id INT AUTO_INCREMENT PRIMARY KEY,
  imei      VARCHAR(20) NOT NULL UNIQUE,
  model     VARCHAR(50) NOT NULL
) ENGINE=InnoDB;

/* SIMs: one SIM can be assigned to at most one active subscription at a time */
CREATE TABLE sim (
  sim_id INT AUTO_INCREMENT PRIMARY KEY,
  iccid  VARCHAR(22) NOT NULL UNIQUE,
  status VARCHAR(20) NOT NULL
) ENGINE=InnoDB;

/* Subscriptions: active lines under an account; bind to plan and SIM */
CREATE TABLE subscription (
  subscription_id INT AUTO_INCREMENT PRIMARY KEY,
  account_id      INT NOT NULL,
  plan_id         INT NOT NULL,
  sim_id          INT NOT NULL UNIQUE,      /* uniqueness enforces 1:1 SIM at a time */
  start_date      DATE NOT NULL,
  end_date        DATE,
  status          VARCHAR(20) NOT NULL,
  CONSTRAINT fk_sub_account
    FOREIGN KEY (account_id) REFERENCES account(account_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_sub_plan
    FOREIGN KEY (plan_id) REFERENCES plan(plan_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_sub_sim
    FOREIGN KEY (sim_id) REFERENCES sim(sim_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* Usage events: atomic records for CALL/SMS/DATA; used for analytics and charging */
CREATE TABLE usage_event (
  usage_id        BIGINT AUTO_INCREMENT PRIMARY KEY,
  subscription_id INT NOT NULL,
  event_time      DATETIME NOT NULL,
  event_type      VARCHAR(20) NOT NULL,     /* values like CALL / SMS / DATA */
  duration_sec    INT,
  data_mb         DECIMAL(10,2),
  charge_amount   DECIMAL(10,2) NOT NULL,
  CONSTRAINT fk_usage_subscription
    FOREIGN KEY (subscription_id) REFERENCES subscription(subscription_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* Cell towers: reference data to contextualize usage by location */
CREATE TABLE cell_tower (
  tower_id   INT AUTO_INCREMENT PRIMARY KEY,
  tower_code VARCHAR(30) NOT NULL UNIQUE,
  district   VARCHAR(50) NOT NULL
) ENGINE=InnoDB;

/* Invoices: monthly bills per account; total_amount stores final charge */
CREATE TABLE invoice (
  invoice_id   INT AUTO_INCREMENT PRIMARY KEY,
  account_id   INT NOT NULL,
  issue_date   DATE NOT NULL,
  due_date     DATE NOT NULL,
  total_amount DECIMAL(10,2) NOT NULL,
  status       VARCHAR(20) NOT NULL,        /* Issued / Paid / Overdue */
  CONSTRAINT fk_invoice_account
    FOREIGN KEY (account_id) REFERENCES account(account_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* Payments: settlements against accounts; method recorded for audits */
CREATE TABLE payment (
  payment_id   INT AUTO_INCREMENT PRIMARY KEY,
  account_id   INT NOT NULL,
  payment_date DATE NOT NULL,
  amount       DECIMAL(10,2) NOT NULL,
  method       VARCHAR(20) NOT NULL,        /* Card / Transfer / Cash */
  CONSTRAINT fk_payment_account
    FOREIGN KEY (account_id) REFERENCES account(account_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* Support tickets: customer service interactions with lifecycle status */
CREATE TABLE support_ticket (
  ticket_id   INT AUTO_INCREMENT PRIMARY KEY,
  customer_id INT NOT NULL,
  created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  subject     VARCHAR(80) NOT NULL,
  status      VARCHAR(20) NOT NULL,         /* Open / In Progress / Closed */
  CONSTRAINT fk_ticket_customer
    FOREIGN KEY (customer_id) REFERENCES customer(customer_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* 
PART 2 – JUNCTION TABLES (M:N) 
*/

/* Plan ↔ Feature (M:N): which features are bundled in each plan */
CREATE TABLE plan_feature (
  plan_id    INT NOT NULL,
  feature_id INT NOT NULL,
  added_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (plan_id, feature_id),
  CONSTRAINT fk_pf_plan
    FOREIGN KEY (plan_id) REFERENCES plan(plan_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_pf_feature
    FOREIGN KEY (feature_id) REFERENCES feature(feature_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* Subscription ↔ AddOn (M:N over time): add-ons purchased per period */
CREATE TABLE subscription_addon (
  subscription_id INT NOT NULL,
  addon_id        INT NOT NULL,
  start_date      DATE NOT NULL,
  end_date        DATE,
  PRIMARY KEY (subscription_id, addon_id, start_date),
  CONSTRAINT fk_sa_subscription
    FOREIGN KEY (subscription_id) REFERENCES subscription(subscription_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_sa_addon
    FOREIGN KEY (addon_id) REFERENCES addon(addon_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* Subscription ↔ Device (M:N over time): device assignment history */
CREATE TABLE subscription_device (
  subscription_id INT NOT NULL,
  device_id       INT NOT NULL,
  assigned_at     TIMESTAMP NOT NULL,
  released_at     TIMESTAMP NULL,
  PRIMARY KEY (subscription_id, device_id, assigned_at),
  CONSTRAINT fk_sd_subscription
    FOREIGN KEY (subscription_id) REFERENCES subscription(subscription_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_sd_device
    FOREIGN KEY (device_id) REFERENCES device(device_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* Customer ↔ Address (M:N): multiple address roles per customer */
CREATE TABLE customer_address (
  customer_id  INT NOT NULL,
  address_id   INT NOT NULL,
  address_type VARCHAR(20) NOT NULL,  /* Home / Billing / Shipping */
  active       TINYINT NOT NULL DEFAULT 1,
  PRIMARY KEY (customer_id, address_id, address_type),
  CONSTRAINT fk_ca_customer
    FOREIGN KEY (customer_id) REFERENCES customer(customer_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_ca_address
    FOREIGN KEY (address_id) REFERENCES address(address_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* 
PART 3 – SUPPORTING INDEXES, DATA & VIEWS 
*/

/* Indexes improve key access paths used in analytics and billing reports */
CREATE INDEX idx_usage_subscription_time
  ON usage_event (subscription_id, event_time);

CREATE INDEX idx_invoice_account_issue
  ON invoice (account_id, issue_date);

/* Sample Data */

INSERT INTO plan (plan_id, plan_name, monthly_fee, status) VALUES
(1, 'Start 5GB',   12.90, 'Active'),
(2, 'Smart 20GB',  19.90, 'Active'),
(3, 'Pro 50GB',    29.90, 'Active'),
(4, 'Legacy 2GB',   9.90, 'Retired');

INSERT INTO feature (feature_id, code, description) VALUES
(1, '5G',        '5G network access'),
(2, 'INTL',      'International calling bundle'),
(3, 'SOCIAL',    'Zero-rated social apps'),
(4, 'ROAM-EU',   'EU roaming included'),
(5, 'WIFI-CALL', 'Wi-Fi calling');

INSERT INTO plan_feature (plan_id, feature_id) VALUES
(1, 3),
(2, 1), (2, 4),
(3, 1), (3, 2), (3, 4), (3, 5),
(4, 2);

INSERT INTO addon (addon_id, addon_name, fee, status) VALUES
(1, 'Extra 5GB',   4.90, 'Active'),
(2, 'Extra 15GB',  8.90, 'Active'),
(3, 'Social Pack', 2.90, 'Active'),
(4, 'Roaming Day', 5.50, 'Active');

INSERT INTO device (device_id, imei, model) VALUES
(1, '356938035643801', 'Pixel 7'),
(2, '352099001761481', 'iPhone 13'),
(3, '354354110987654', 'Galaxy S22'),
(4, '353322110000777', 'Xiaomi 12'),
(5, '351111990123456', 'OnePlus 10'),
(6, '358888770112233', 'iPhone 14');

INSERT INTO sim (sim_id, iccid, status) VALUES
(1, '8944111122223333444', 'Assigned'),
(2, '8944111122223333555', 'Assigned'),
(3, '8944111122223333666', 'Assigned'),
(4, '8944111122223333777', 'Assigned'),
(5, '8944111122223333888', 'Assigned'),
(6, '8944111122223333999', 'Available');

INSERT INTO cell_tower (tower_id, tower_code, district) VALUES
(1, 'CT-ALPHA',  'Central'),
(2, 'CT-BRAVO',  'North'),
(3, 'CT-CHARLIE','East'),
(4, 'CT-DELTA',  'South');

INSERT INTO customer (customer_id, first_name, last_name, email, phone_number, date_of_birth) VALUES
(1, 'Aylin',  'Kara',   'aylin.kara@example.com',  '+49-151-1000001', '1994-06-12'),
(2, 'Emre',   'Demir',  'emre.demir@example.com',  '+49-151-1000002', '1991-02-03'),
(3, 'Selin',  'Aksoy',  'selin.aksoy@example.com', '+49-151-1000003', '1996-10-25'),
(4, 'Can',    'Yildiz', 'can.yildiz@example.com',  '+49-151-1000004', '1988-11-07'),
(5, 'Mert',   'Arslan', 'mert.arslan@example.com', '+49-151-1000005', '1993-03-18');

INSERT INTO address (address_id, line1, city, postal_code, country) VALUES
(1, 'Karlstr. 10',  'Berlin',   '10115', 'Germany'),
(2, 'Mauerweg 5',   'Berlin',   '10999', 'Germany'),
(3, 'Hafenstr. 7',  'Hamburg',  '20095', 'Germany'),
(4, 'Altstadt 12',  'Munich',   '80331', 'Germany'),
(5, 'Rheinweg 20',  'Cologne',  '50667', 'Germany'),
(6, 'Neckarallee 3','Stuttgart','70173', 'Germany');

INSERT INTO customer_address (customer_id, address_id, address_type, active) VALUES
(1, 1, 'Home',     1),
(1, 2, 'Billing',  1),
(2, 3, 'Home',     1),
(3, 4, 'Home',     1),
(4, 5, 'Home',     1),
(5, 6, 'Home',     1);


INSERT INTO account (account_id, customer_id, account_number, status) VALUES
(1, 1, 'ACCT-1001', 'Active'),
(2, 1, 'ACCT-1002', 'Active'),
(3, 2, 'ACCT-2001', 'Active'),
(4, 3, 'ACCT-3001', 'Closed'),
(5, 4, 'ACCT-4001', 'Active'),
(6, 5, 'ACCT-5001', 'Active');

INSERT INTO subscription (subscription_id, account_id, plan_id, sim_id, start_date, end_date, status) VALUES
(1, 1, 2, 1, '2025-05-01', NULL, 'Active'),
(2, 1, 1, 2, '2025-03-10', NULL, 'Active'),
(3, 3, 3, 3, '2025-01-15', NULL, 'Active'),
(4, 4, 4, 4, '2024-11-20', '2025-04-30', 'Inactive'),
(5, 5, 2, 5, '2025-06-05', NULL, 'Active');

INSERT INTO subscription_device (subscription_id, device_id, assigned_at, released_at) VALUES
(1, 2, '2025-05-01 09:00:00', NULL),
(2, 1, '2025-03-10 10:00:00', NULL),
(3, 3, '2025-01-15 11:00:00', NULL),
(4, 4, '2024-11-20 08:30:00', '2025-04-30 18:00:00'),
(5, 6, '2025-06-05 14:20:00', NULL);

INSERT INTO subscription_addon (subscription_id, addon_id, start_date, end_date) VALUES
(1, 1, '2025-05-01', NULL),
(1, 3, '2025-06-01', NULL),
(2, 1, '2025-03-10', '2025-06-10'),
(3, 2, '2025-02-01', NULL),
(5, 4, '2025-06-15', NULL);


INSERT INTO usage_event (usage_id, subscription_id, event_time, event_type, duration_sec, data_mb, charge_amount) VALUES
(1, 1, '2025-06-01 12:05:00', 'CALL', 180,   NULL, 0.90),
(2, 1, '2025-06-01 13:40:00', 'DATA', NULL,  250,  1.50),
(3, 2, '2025-06-02 09:10:00', 'SMS',  NULL,  NULL, 0.10),
(4, 3, '2025-06-03 20:30:00', 'DATA', NULL,  1024, 4.10),
(5, 5, '2025-06-04 07:55:00', 'CALL', 60,    NULL, 0.40),
(6, 3, '2025-07-02 10:00:00', 'DATA', NULL,  2048, 7.90),
(7, 1, '2025-07-03 18:25:00', 'DATA', NULL,  600,  2.10),
(8, 2, '2025-07-05 21:00:00', 'CALL', 240,   NULL, 1.20);

INSERT INTO invoice (invoice_id, account_id, issue_date, due_date, total_amount, status) VALUES
(1, 1, '2025-06-01', '2025-06-15', 39.90, 'Paid'),
(2, 1, '2025-07-01', '2025-07-15', 44.20, 'Issued'),
(3, 3, '2025-06-01', '2025-06-15', 59.80, 'Paid'),
(4, 3, '2025-07-01', '2025-07-15', 68.30, 'Issued'),
(5, 4, '2025-04-01', '2025-04-15', 12.90, 'Overdue'),
(6, 5, '2025-06-01', '2025-06-15', 24.80, 'Paid'),
(7, 6, '2025-06-01', '2025-06-15', 19.90, 'Paid'),
(8, 6, '2025-07-01', '2025-07-15', 21.40, 'Issued');

INSERT INTO payment (payment_id, account_id, payment_date, amount, method) VALUES
(1, 1, '2025-06-10', 39.90, 'Card'),
(2, 3, '2025-06-10', 59.80, 'Transfer'),
(3, 5, '2025-06-12', 24.80, 'Card'),
(4, 6, '2025-06-11', 19.90, 'Card');

INSERT INTO support_ticket (ticket_id, customer_id, subject, status) VALUES
(1, 1, 'SIM replacement request', 'Closed'),
(2, 2, 'Invoice question',       'Open'),
(3, 3, 'Poor signal at home',    'In Progress'),
(4, 4, 'Change of address',      'Closed'),
(5, 5, 'Add-on not active',      'Open');

/* Views */

/* Revenue by plan per month – for finance reporting (allocation assumes
   invoices are associated with the plans of accounts’ active subscriptions) */
CREATE OR REPLACE VIEW vw_monthly_revenue_by_plan AS
SELECT
  p.plan_name,
  DATE_FORMAT(i.issue_date, '%Y-%m') AS month,
  SUM(i.total_amount) AS total_revenue
FROM invoice i
JOIN account a      ON a.account_id = i.account_id
JOIN subscription s ON s.account_id = a.account_id
JOIN plan p         ON p.plan_id = s.plan_id
GROUP BY p.plan_name, DATE_FORMAT(i.issue_date, '%Y-%m');

/* Monthly data usage per subscription – for network planning & trend analysis */
CREATE OR REPLACE VIEW vw_data_usage_trend AS
SELECT
  u.subscription_id,
  DATE_FORMAT(u.event_time, '%Y-%m') AS month,
  SUM(CASE WHEN u.event_type = 'DATA' THEN IFNULL(u.data_mb,0) ELSE 0 END) AS total_data_mb
FROM usage_event u
GROUP BY u.subscription_id, DATE_FORMAT(u.event_time, '%Y-%m');

/* 
   PART 4: Performance & Advanced Queries
*/

USE telecom_db;

/* I quickly check existing indexes if needed for sanity. */
-- SHOW INDEX FROM usage_event;
-- SHOW INDEX FROM invoice;

/* 1) Monthly data usage for one subscription: naive vs optimized. */

/* Naive version uses a join and filters after the join. */
EXPLAIN SELECT
  s.subscription_id,
  DATE_FORMAT(u.event_time, '%Y-%m') AS month,
  SUM(CASE WHEN u.event_type = 'DATA' THEN IFNULL(u.data_mb,0) ELSE 0 END) AS total_data_mb
FROM usage_event u IGNORE INDEX (idx_usage_subscription_time)
JOIN subscription s ON s.subscription_id = u.subscription_id
WHERE s.subscription_id = 1
GROUP BY s.subscription_id, DATE_FORMAT(u.event_time, '%Y-%m');

/* I also run the query to see the actual result. */
SELECT
  s.subscription_id,
  DATE_FORMAT(u.event_time, '%Y-%m') AS month,
  SUM(CASE WHEN u.event_type = 'DATA' THEN IFNULL(u.data_mb,0) ELSE 0 END) AS total_data_mb
FROM usage_event u
JOIN subscription s ON s.subscription_id = u.subscription_id
WHERE s.subscription_id = 1
GROUP BY s.subscription_id, DATE_FORMAT(u.event_time, '%Y-%m');

/* Optimized version pushes the filter to the fact table and limits the time window. */
EXPLAIN SELECT
  u.subscription_id,
  DATE_FORMAT(u.event_time, '%Y-%m') AS month,
  SUM(CASE WHEN u.event_type = 'DATA' THEN IFNULL(u.data_mb,0) ELSE 0 END) AS total_data_mb
FROM usage_event u
WHERE u.subscription_id = 1
  AND u.event_time >= DATE_SUB(CURDATE(), INTERVAL 12 MONTH)
GROUP BY u.subscription_id, DATE_FORMAT(u.event_time, '%Y-%m');

SELECT
  u.subscription_id,
  DATE_FORMAT(u.event_time, '%Y-%m') AS month,
  SUM(CASE WHEN u.event_type = 'DATA' THEN IFNULL(u.data_mb,0) ELSE 0 END) AS total_data_mb
FROM usage_event u
WHERE u.subscription_id = 1
  AND u.event_time >= DATE_SUB(CURDATE(), INTERVAL 12 MONTH)
GROUP BY u.subscription_id, DATE_FORMAT(u.event_time, '%Y-%m');

/* 2) JOIN + GROUP BY/HAVING finds heavy data accounts in the last 60 days. */
SELECT
  a.account_id,
  SUM(CASE WHEN u.event_type = 'DATA' THEN IFNULL(u.data_mb,0) ELSE 0 END) AS data_mb_60d
FROM account a
JOIN subscription s ON s.account_id = a.account_id
JOIN usage_event u ON u.subscription_id = s.subscription_id
WHERE u.event_time >= DATE_SUB(CURDATE(), INTERVAL 60 DAY)
GROUP BY a.account_id
HAVING data_mb_60d > 2048;

/* 3) CASE segmentation classifies subscriptions by 30-day data. */
SELECT
  s.subscription_id,
  SUM(CASE WHEN u.event_type='DATA' THEN IFNULL(u.data_mb,0) ELSE 0 END) AS data_mb_30d,
  CASE
    WHEN SUM(CASE WHEN u.event_type='DATA' THEN IFNULL(u.data_mb,0) ELSE 0 END) < 500  THEN 'Low'
    WHEN SUM(CASE WHEN u.event_type='DATA' THEN IFNULL(u.data_mb,0) ELSE 0 END) < 2000 THEN 'Medium'
    ELSE 'High'
  END AS usage_segment
FROM subscription s
LEFT JOIN usage_event u
  ON u.subscription_id = s.subscription_id
 AND u.event_time >= DATE_SUB(CURDATE(), INTERVAL 30 DAY)
GROUP BY s.subscription_id;

/* 4) A correlated subquery finds payments larger than the latest invoice per account. */
SELECT
  p.account_id,
  p.payment_date,
  p.amount
FROM payment p
WHERE p.amount > (
  SELECT i.total_amount
  FROM invoice i
  WHERE i.account_id = p.account_id
  ORDER BY i.issue_date DESC
  LIMIT 1
);

/* 5) A window function ranks top 3 accounts by monthly invoice totals. */
SELECT month, account_id, total_amount, rnk
FROM (
  SELECT
    DATE_FORMAT(i.issue_date, '%Y-%m') AS month,
    i.account_id,
    SUM(i.total_amount) AS total_amount,
    DENSE_RANK() OVER (
      PARTITION BY DATE_FORMAT(i.issue_date, '%Y-%m')
      ORDER BY SUM(i.total_amount) DESC
    ) AS rnk
  FROM invoice i
  GROUP BY month, i.account_id
) t
WHERE rnk <= 3
ORDER BY month, rnk, account_id;

/* (Bonus) EXISTS example lists customers who had no invoices last month. */
SELECT c.customer_id, c.first_name, c.last_name
FROM customer c
WHERE NOT EXISTS (
  SELECT 1
  FROM account a
  JOIN invoice i ON i.account_id = a.account_id
  WHERE a.customer_id = c.customer_id
    AND i.issue_date >= DATE_FORMAT(DATE_SUB(CURDATE(), INTERVAL 1 MONTH), '%Y-%m-01')
    AND i.issue_date <  DATE_FORMAT(CURDATE(), '%Y-%m-01')
);

/* 
   PART 5: CAP Theorem 
*/

/* This part is explained in the written report with definitions and trade-offs. */
/* I will discuss Consistency, Availability, and Partition Tolerance with examples. */
/* I will justify which two properties a global telecom system would prioritize. */

/* 
   PART 6: Performance and Optimization
*/

/* I confirm table statistics so the optimizer has fresh metadata. */
ANALYZE TABLE usage_event, invoice;

/* 6.1 Invoice aggregation: naive full-scan vs selective and indexed. */

/* Naive version aggregates all months and can scan the whole table. */
EXPLAIN SELECT
  DATE_FORMAT(issue_date, '%Y-%m') AS month,
  SUM(total_amount) AS total_amount
FROM invoice
GROUP BY month;

/* Optimized version narrows to one account and a bounded time window. */
EXPLAIN SELECT
  DATE_FORMAT(issue_date, '%Y-%m') AS month,
  SUM(total_amount) AS total_amount
FROM invoice
WHERE account_id = 1
  AND issue_date >= '2025-01-01'
GROUP BY month;

/* 6.2 Rewrite a correlated subquery using a window function for better reuse. */

/* Original pattern uses a correlated subquery per payment row. */
EXPLAIN SELECT
  p.account_id, p.payment_date, p.amount
FROM payment p
WHERE p.amount > (
  SELECT i.total_amount
  FROM invoice i
  WHERE i.account_id = p.account_id
  ORDER BY i.issue_date DESC
  LIMIT 1
);

/* Rewritten pattern precomputes the latest invoice per account with a CTE. */
WITH latest_invoice AS (
  SELECT
    i.account_id,
    i.total_amount,
    ROW_NUMBER() OVER (PARTITION BY i.account_id ORDER BY i.issue_date DESC) AS rn
  FROM invoice i
)
SELECT p.account_id, p.payment_date, p.amount
FROM payment p
JOIN latest_invoice li
  ON li.account_id = p.account_id AND li.rn = 1
WHERE p.amount > li.total_amount;


