# 📊 GA360 SQL Playbook

> Exploratory SQL analysis on the Google Analytics 360 public dataset using Google BigQuery.

![BigQuery](https://img.shields.io/badge/Google_BigQuery-4285F4?style=for-the-badge&logo=googlebigquery&logoColor=white)
![SQL](https://img.shields.io/badge/SQL-informational?style=for-the-badge&logo=postgresql&logoColor=white)
![Status](https://img.shields.io/badge/Status-Active-brightgreen?style=for-the-badge)

---

## I. Introduction

This project contains a series of SQL queries written in **BigQuery Standard SQL**, exploring the publicly available **Google Analytics 360 Sample Dataset**. The dataset captures obfuscated web session data from the Google Merchandise Store, including traffic sources, user behavior, device information, and e-commerce transactions — making it an ideal sandbox for practicing real-world web analytics queries.

---

## II. Requirements

To run these queries, you will need:

- ✅ A [Google Cloud Platform account](https://cloud.google.com/)
- ✅ A project created on Google Cloud Platform
- ✅ [Google BigQuery API](https://console.cloud.google.com/apis/library/bigquery.googleapis.com) enabled
- ✅ Access to the BigQuery console, SQL query editor, or a compatible IDE

---

## III. Dataset Access

The dataset is publicly available on Google BigQuery. Follow these steps to access it:

1. Log in to your **Google Cloud Platform** account and create or select a project.
2. Navigate to the **BigQuery console**.
3. In the left navigation panel, click **"Add Data"** → **"Search a project"**.
4. Enter the project ID:
   ```
   bigquery-public-data.google_analytics_sample
   ```
5. Click on the **`ga_sessions_*`** table to open and explore it.

> 💡 The dataset uses a wildcard table structure (`ga_sessions_YYYYMMDD`). Use `_TABLE_SUFFIX` in your `WHERE` clause to filter by date range.

---

## IV. Exploring the Dataset

This project includes **10 SQL queries**, each targeting a specific analytical question about user behavior and e-commerce performance.

---

### Query 01 — Total Visits, Pageviews, Transactions & Revenue by Month

**Goal:** Calculate aggregate metrics for January, February, and March 2017, ordered by month.

```sql
SELECT
  FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date)) AS month,
  SUM(totals.visits)       AS total_visits,
  SUM(totals.pageviews)    AS total_pageviews,
  SUM(totals.transactions) AS total_transactions,
  ROUND(SUM(totals.totalTransactionRevenue) / 1e6, 2) AS total_revenue
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20170101' AND '20170331'
GROUP BY month
ORDER BY month;
```

---

### Query 02 — Bounce Rate by Traffic Source (July 2017)

**Goal:** Identify which traffic sources have the highest bounce rates.

```sql
SELECT
  trafficSource.source,
  SUM(totals.visits)                                           AS total_visits,
  SUM(totals.bounces)                                          AS total_bounces,
  ROUND(SUM(totals.bounces) / SUM(totals.visits) * 100, 2)    AS bounce_rate
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201707*`
GROUP BY trafficSource.source
ORDER BY total_visits DESC;
```

---

### Query 03 — Revenue by Traffic Source (Weekly & Monthly — June 2017)

**Goal:** Compare revenue contribution across traffic sources at both weekly and monthly granularity.

```sql
with 
month_data as(
  SELECT
    "Month" as time_type,
    format_date("%Y%m", parse_date("%Y%m%d", date)) as month,
    trafficSource.source AS source,
    SUM(p.productRevenue)/1000000 AS revenue
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201706*`,
    unnest(hits) hits,
    unnest(product) p
  WHERE p.productRevenue is not null
  GROUP BY 1,2,3
  order by revenue DESC
),

week_data as(
  SELECT
    "Week" as time_type,
    format_date("%Y%W", parse_date("%Y%m%d", date)) as week,
    trafficSource.source AS source,
    SUM(p.productRevenue)/1000000 AS revenue
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201706*`,
    unnest(hits) hits,
    unnest(product) p
  WHERE p.productRevenue is not null
  GROUP BY 1,2,3
  order by revenue DESC
)

select * from month_data
union all
select * from week_data;
order by time_type
```

---

### Query 04 — Conversion Rate by Traffic Source (2017)

**Goal:** Identify which traffic sources drive the highest purchase conversion rates, filtered to sources with at least 50 transactions.

```sql
SELECT
  t1.trafficSource.source                                              AS source,
  SUM(t1.totals.visits)                                               AS visits,
  SUM(t1.totals.transactions)                                         AS transactions,
  SAFE_DIVIDE(SUM(t1.totals.transactions), SUM(t1.totals.visits))     AS conversion_rate
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_2017*` AS t1
GROUP BY source
HAVING transactions >= 50
ORDER BY conversion_rate DESC;
```

---

### Query 05 — Average Pageviews by Purchaser Type (June & July 2017)

**Goal:** Compare average pageviews between users who made a purchase and those who did not, using CTE + FULL JOIN.

```sql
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
```

---

### Query 06 — Average Transactions per User (July 2017)

**Goal:** Find the average number of transactions per purchasing user in July 2017.

```sql
SELECT
  FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date))                  AS month,
  SUM(totals.transactions) / COUNT(DISTINCT fullVisitorId)          AS avg_total_transactions_per_user
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_201707*`,
  UNNEST(hits) hits,
  UNNEST(product) product
WHERE totals.transactions >= 1
  AND product.productRevenue IS NOT NULL
GROUP BY month;
```

---

### Query 07 — Revenue Contribution by Device Category

**Goal:** Calculate each device category's share of total revenue across all sessions.

```sql
WITH raw_data AS (
  SELECT
    device.deviceCategory                                              AS device,
    SUM(productRevenue) / 1000000                                     AS revenue_by_device,
    (
      SELECT SUM(productRevenue) / 1000000
      FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`,
        UNNEST(hits) hits,
        UNNEST(product) product
      WHERE totals.transactions >= 1
        AND product.productRevenue IS NOT NULL
    )                                                                  AS total_revenue
  FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`,
    UNNEST(hits) hits,
    UNNEST(product) product
  WHERE totals.transactions >= 1
    AND product.productRevenue IS NOT NULL
  GROUP BY device
  ORDER BY revenue_by_device DESC
)
SELECT
  device,
  revenue_by_device,
  total_revenue,
  ROUND(100.00 * (revenue_by_device / total_revenue), 2) AS ratio
FROM raw_data;
```

---

### Query 08 — Cross-Sell: Products Bought with "YouTube Men's Vintage Henley" (July 2017)

**Goal:** Find other products purchased by customers who also bought "YouTube Men's Vintage Henley", ranked by quantity.

```sql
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
```

---

### Query 09 — Cohort Funnel: Product View → Add-to-Cart → Purchase (Jan–Mar 2017)

**Goal:** Map the conversion funnel from product view to add-to-cart to purchase for Q1 2017. Two approaches shown.

**Method 1 — Separate CTEs with LEFT JOIN:**

```sql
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
```

**Method 2 — Single CTE with `COUNT(CASE WHEN)`:**

```sql
WITH product_data AS (
  SELECT
    FORMAT_DATE('%Y%m', PARSE_DATE('%Y%m%d', date))                                                         AS month,
    COUNT(CASE WHEN eCommerceAction.action_type = '2' THEN product.v2ProductName END)                        AS num_product_view,
    COUNT(CASE WHEN eCommerceAction.action_type = '3' THEN product.v2ProductName END)                        AS num_add_to_cart,
    COUNT(CASE WHEN eCommerceAction.action_type = '6' AND product.productRevenue IS NOT NULL
               THEN product.v2ProductName END)                                                               AS num_purchase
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
```

> 💡 **Note:** Method 2 is more concise and avoids multiple JOIN operations. Both produce equivalent results.

---

### Query 10 — Weekly Revenue & Cumulative Revenue (May–July 2017)

**Goal:** Calculate weekly revenue and running cumulative revenue from May to July 2017 using a window function.

```sql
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
  ROUND(weekly_revenue, 2)                                                                            AS weekly_revenue,
  ROUND(SUM(weekly_revenue) OVER (ORDER BY week ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2) AS cumulative_revenue
FROM raw_data
ORDER BY week;
```

---

## V. Key Takeaways

| # | Query Topic | Technique Used |
|---|-------------|----------------|
| 01 | Monthly aggregation | `FORMAT_DATE`, `SUM`, `GROUP BY` |
| 02 | Bounce rate by source | Ratio calculation, `ORDER BY` |
| 03 | Revenue by week & month | `UNION ALL`, `FORMAT_DATE` |
| 04 | Pageviews: buyers vs non-buyers | CTE, `JOIN`, conditional filter |
| 05 | Avg revenue per user | `COUNT(DISTINCT)`, division |
| 06 | Product revenue per transaction | `UNNEST`, `AVG` |
| 07 | Cross-sell analysis | CTE, `JOIN`, `UNNEST` |
| 08 | Funnel conversion rate | Multi-CTE, action_type filter |

---

## VI. References

- [Google Analytics Sample Dataset — BigQuery Docs](https://support.google.com/analytics/answer/7586738)
- [BigQuery Standard SQL Reference](https://cloud.google.com/bigquery/docs/reference/standard-sql/query-syntax)
- [GA360 Schema Documentation](https://support.google.com/analytics/answer/3437719)
