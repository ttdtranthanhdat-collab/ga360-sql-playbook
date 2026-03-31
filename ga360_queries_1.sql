-- ============================================================
-- GA360 SQL Playbook
-- Dataset: bigquery-public-data.google_analytics_sample
-- ============================================================


-- Query 01: Calculate total visits, pageviews, transactions and revenue
--           for January, February and March 2017, ordered by month.

SELECT
  FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date)) AS month,
  SUM(totals.visits)                               AS total_visits,
  SUM(totals.pageviews)                            AS total_pageviews,
  SUM(totals.transactions)                         AS total_transactions,
  ROUND(SUM(totals.totalTransactionRevenue) / 1e6, 2) AS total_revenue
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20170101' AND '20170331'
GROUP BY month
ORDER BY month;


-- ============================================================
-- Query 02: Bounce rate by traffic source in July 2017
--           (ordered by total visits desc)

SELECT
  trafficSource.source,
  SUM(totals.visits)                                        AS total_visits,
  SUM(totals.bounces)                                       AS total_bounces,
  ROUND(SUM(totals.bounces) / SUM(totals.visits) * 100, 2) AS bounce_rate
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201707*`
GROUP BY trafficSource.source
ORDER BY total_visits DESC;


-- ============================================================
-- Query 03: Revenue by traffic source — weekly & monthly in June 2017
--           (ordered by time_type)

WITH month_data AS (
  SELECT
    'Month'                                                        AS time_type,
    FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date))               AS time,
    trafficSource.source                                           AS source,
    SUM(p.productRevenue) / 1000000                               AS revenue
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201706*`,
    UNNEST(hits) hits,
    UNNEST(product) p
  WHERE p.productRevenue IS NOT NULL
  GROUP BY 1, 2, 3
  ORDER BY revenue DESC
),
week_data AS (
  SELECT
    'Week'                                                         AS time_type,
    FORMAT_DATE('%Y%W', PARSE_DATE('%Y%m%d', date))               AS time,
    trafficSource.source                                           AS source,
    SUM(p.productRevenue) / 1000000                               AS revenue
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201706*`,
    UNNEST(hits) hits,
    UNNEST(product) p
  WHERE p.productRevenue IS NOT NULL
  GROUP BY 1, 2, 3
  ORDER BY revenue DESC
)
SELECT * FROM month_data
UNION ALL
SELECT * FROM week_data
ORDER BY time_type;


-- ============================================================
-- Query 04: Conversion rate by traffic source in 2017
--           (only sources with >= 50 transactions, ordered by conversion_rate desc)

SELECT
  t1.trafficSource.source                                              AS source,
  SUM(t1.totals.visits)                                               AS visits,
  SUM(t1.totals.transactions)                                         AS transactions,
  SAFE_DIVIDE(SUM(t1.totals.transactions), SUM(t1.totals.visits))     AS conversion_rate
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_2017*` AS t1
GROUP BY source
HAVING transactions >= 50
ORDER BY conversion_rate DESC;


-- ============================================================
-- Query 05: Average number of pageviews by purchaser type
--           (purchasers vs non-purchasers) in June & July 2017

WITH purchaser_data AS (
  SELECT
    FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date))      AS month,
    SUM(totals.pageviews) / COUNT(DISTINCT fullVisitorId) AS avg_pageviews_purchase
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_2017*`,
    UNNEST(hits) hits,
    UNNEST(product) product
  WHERE _table_suffix BETWEEN '0601' AND '0731'
    AND totals.transactions >= 1
    AND product.productRevenue IS NOT NULL
  GROUP BY month
),
non_purchaser_data AS (
  SELECT
    FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date))      AS month,
    SUM(totals.pageviews) / COUNT(DISTINCT fullVisitorId) AS avg_pageviews_non_purchase
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_2017*`,
    UNNEST(hits) hits,
    UNNEST(product) product
  WHERE _table_suffix BETWEEN '0601' AND '0731'
    AND totals.transactions IS NULL
    AND product.productRevenue IS NULL
  GROUP BY month
)
SELECT
  pd.*,
  avg_pageviews_non_purchase
FROM purchaser_data pd
FULL JOIN non_purchaser_data USING (month)
ORDER BY pd.month;


-- ============================================================
-- Query 06: Average number of transactions per user
--           that made a purchase in July 2017

SELECT
  FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date))         AS month,
  SUM(totals.transactions) / COUNT(DISTINCT fullVisitorId) AS avg_total_transactions_per_user
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201707*`,
  UNNEST(hits) hits,
  UNNEST(product) product
WHERE totals.transactions >= 1
  AND product.productRevenue IS NOT NULL
GROUP BY month;


-- ============================================================
-- Query 07: Revenue contribution by device category
--           (ordered by ratio desc)

WITH raw_data AS (
  SELECT
    device.deviceCategory                 AS device,
    SUM(productRevenue) / 1000000         AS revenue_by_device,
    (
      SELECT SUM(productRevenue) / 1000000
      FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`,
        UNNEST(hits) hits,
        UNNEST(product) product
      WHERE totals.transactions >= 1
        AND product.productRevenue IS NOT NULL
    )                                     AS total_revenue
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`,
    UNNEST(hits) hits,
    UNNEST(product) product
  WHERE totals.transactions >= 1
    AND product.productRevenue IS NOT NULL
  GROUP BY device
)
SELECT
  device,
  revenue_by_device,
  total_revenue,
  ROUND(100.00 * (revenue_by_device / total_revenue), 2) AS ratio
FROM raw_data
ORDER BY ratio DESC;


-- ============================================================
-- Query 08: Other products purchased by customers who bought
--           "YouTube Men's Vintage Henley" in July 2017
--           (ordered by quantity desc)

WITH buyer_list AS (
  SELECT DISTINCT fullVisitorId
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201707*`,
    UNNEST(hits) AS hits,
    UNNEST(hits.product) AS product
  WHERE product.v2ProductName = "YouTube Men's Vintage Henley"
    AND totals.transactions >= 1
    AND product.productRevenue IS NOT NULL
)
SELECT
  product.v2ProductName        AS other_purchased_products,
  SUM(product.productQuantity) AS quantity
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201707*`,
  UNNEST(hits) AS hits,
  UNNEST(hits.product) AS product
JOIN buyer_list USING (fullVisitorId)
WHERE product.v2ProductName != "YouTube Men's Vintage Henley"
  AND product.productRevenue IS NOT NULL
  AND totals.transactions >= 1
GROUP BY other_purchased_products
ORDER BY quantity DESC;


-- ============================================================
-- Query 09: Cohort map — product view → add-to-cart → purchase
--           in January, February and March 2017

-- Method 1: Separate CTEs with LEFT JOIN
WITH product_view AS (
  SELECT
    FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date)) AS month,
    COUNT(product.productSKU)                        AS num_product_view
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`,
    UNNEST(hits) AS hits,
    UNNEST(hits.product) AS product
  WHERE _TABLE_SUFFIX BETWEEN '20170101' AND '20170331'
    AND hits.eCommerceAction.action_type = '2'
  GROUP BY 1
),
add_to_cart AS (
  SELECT
    FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date)) AS month,
    COUNT(product.productSKU)                        AS num_addtocart
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`,
    UNNEST(hits) AS hits,
    UNNEST(hits.product) AS product
  WHERE _TABLE_SUFFIX BETWEEN '20170101' AND '20170331'
    AND hits.eCommerceAction.action_type = '3'
  GROUP BY 1
),
purchase AS (
  SELECT
    FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date)) AS month,
    COUNT(product.productSKU)                        AS num_purchase
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`,
    UNNEST(hits) AS hits,
    UNNEST(hits.product) AS product
  WHERE _TABLE_SUFFIX BETWEEN '20170101' AND '20170331'
    AND hits.eCommerceAction.action_type = '6'
    AND product.productRevenue IS NOT NULL
  GROUP BY 1
)
SELECT
  pv.*,
  num_addtocart,
  num_purchase,
  ROUND(num_addtocart * 100 / num_product_view, 2) AS add_to_cart_rate,
  ROUND(num_purchase  * 100 / num_product_view, 2) AS purchase_rate
FROM product_view pv
LEFT JOIN add_to_cart a ON pv.month = a.month
LEFT JOIN purchase    p ON pv.month = p.month
ORDER BY pv.month;


-- Method 2: Single CTE with COUNT(CASE WHEN) — more concise
WITH product_data AS (
  SELECT
    FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date))                                                AS month,
    COUNT(CASE WHEN eCommerceAction.action_type = '2' THEN product.v2ProductName END)               AS num_product_view,
    COUNT(CASE WHEN eCommerceAction.action_type = '3' THEN product.v2ProductName END)               AS num_add_to_cart,
    COUNT(CASE WHEN eCommerceAction.action_type = '6'
               AND product.productRevenue IS NOT NULL  THEN product.v2ProductName END)              AS num_purchase
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`,
    UNNEST(hits) AS hits,
    UNNEST(hits.product) AS product
  WHERE _table_suffix BETWEEN '20170101' AND '20170331'
    AND eCommerceAction.action_type IN ('2', '3', '6')
  GROUP BY month
  ORDER BY month
)
SELECT
  *,
  ROUND(num_add_to_cart / num_product_view * 100, 2) AS add_to_cart_rate,
  ROUND(num_purchase    / num_product_view * 100, 2) AS purchase_rate
FROM product_data;


-- ============================================================
-- Query 10: Weekly revenue and cumulative revenue
--           from May to July 2017

WITH raw_data AS (
  SELECT
    FORMAT_DATE('%Y-%W', PARSE_DATE('%Y%m%d', date)) AS week,
    SUM(p.productRevenue) / 1000000                  AS weekly_revenue
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_2017*`,
    UNNEST(hits) hits,
    UNNEST(product) p
  WHERE _table_suffix BETWEEN '0501' AND '0731'
    AND p.productRevenue IS NOT NULL
  GROUP BY week
  ORDER BY week
)
SELECT
  week,
  ROUND(weekly_revenue, 2)                                                                              AS weekly_revenue,
  ROUND(SUM(weekly_revenue) OVER (ORDER BY week ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2)  AS cumulative_revenue
FROM raw_data
ORDER BY week;
