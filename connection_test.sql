CREATE DATABASE tmp;

CREATE TABLE tmp.site_visits  (
date              String,
timestamp         String,
user_client_id    Int64,
action_type       String,
placement_type    String,
placement_id      Int64,
user_visit_url    String
) ENGINE = Log


CREATE DATABASE raw;

CREATE TABLE raw.site_visits (
date              DateTime,
timestamp         DateTime,
user_client_id    Int64,
action_type       String,
placement_type    String,
placement_id      Int64,
user_visit_url    String,
insert_time DateTime,
hash String
) ENGINE = MergeTree()
PARTITION BY toYYYYMM(date)
ORDER BY date

CREATE TABLE tmp.user_payments (
date              String,
timestamp         String,
user_client_id    Int64,
item              String,
price             Int64,
quantity          Int64,
amount            Float64,
discount          Float64,
order_id          Int64,
status            String
) ENGINE = Log

CREATE TABLE raw.user_payments(
date              DateTime,
timestamp         DateTime,
user_client_id    Int64,
item              String,
price             Int64,
quantity          Int64,
amount            Float64,
discount          Float64,
order_id          Int64,
status            String,
insert_time DateTime,
hash String
) ENGINE = MergeTree()
PARTITION BY toYYYYMM(date)
ORDER BY date

CREATE DATABASE dwh_kulsi;

CREATE VIEW IF NOT EXISTS dwh_kulsi.user_visits AS
SELECT toDate(date) AS date, action_type, placement_type, user_visit_url, count(DISTINCT user_client_id) AS cnt_uniq_users, count(user_client_id) AS cnt_actions
FROM raw.site_visits
GROUP BY date, action_type, placement_type, user_visit_url;

CREATE TABLE IF NOT EXISTS dwh_kulsi.user_visits_new
        (`date` Date,
       `action_type` LowCardinality(String),
       `placement_type` LowCardinality(String),
       `user_visit_url` String,
       `cnt_uniq_users` UInt32,
       `cnt_actions` UInt32)
ENGINE = SummingMergeTree
ORDER BY (date, action_type, placement_type, user_visit_url);

CREATE MATERIALIZED VIEW if not exists dwh_kulsi.user_visits_new_mv TO dwh_kulsi.user_visits_new AS
select
    toDate(date) as date,
       action_type,
       placement_type,
       user_visit_url,
       count(distinct user_client_id) as cnt_uniq_users,
       count(user_client_id) as cnt_actions

from raw.site_visits
group by date, action_type, placement_type, user_visit_url;

INSERT INTO dwh_kulsi.user_visits_new SELECT
    toDate(date) as date,
       action_type,
       placement_type,
       user_visit_url,
       count(distinct user_client_id) as cnt_uniq_users,
       count(user_client_id) as cnt_actions

from raw.site_visits
group by date, action_type, placement_type, user_visit_url;

CREATE TABLE IF NOT EXISTS dwh_kulsi.item_payments
(
    `date` Date,
    `item` LowCardinality(String),
    `status` LowCardinality(String),
    `total_amount` Float32,
    `total_quantity` UInt32,
    `total_discount` Float32,
    `cnt_uniq_users` UInt16,
    `cnt_statuses` UInt16
)
ENGINE = SummingMergeTree
ORDER BY (date, item, status);

CREATE MATERIALIZED VIEW IF NOT EXISTS dwh_kulsi.item_payments_mv TO dwh_kulsi.item_payments AS
SELECT toDate(date) AS date, item, status, sum(amount) as total_amount, sum(quantity) as total_quantity, sum(price*quantity) - sum(amount) as total_discount, count(DISTINCT user_client_id) as cnt_uniq_users, count(user_client_id) as cnt_statuses
FROM raw.user_payments
GROUP BY (date, item, status);

INSERT INTO dwh_kulsi.item_payments SELECT
    toDate(date) AS date,
       item,
       status,
       sum(amount) AS total_amount,
       sum(quantity) AS total_quantity,
       sum(price*quantity) - sum(amount) AS total_discount,
       count(DISTINCT user_client_id) AS cnt_uniq_users,
       count(user_client_id) AS cnt_statuses

FROM raw.user_payments
GROUP BY date, item, status;
