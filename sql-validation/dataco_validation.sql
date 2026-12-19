-- DataCo 供應鏈資料集：以 SQL 驗證 Power BI 儀表板
-- 工具：DB Browser for SQLite
-- 資料表：dataco（Excel 另存 CSV 後匯入，勾選「第一行為欄位名稱」）
-- 清理規則：商品描述（Product Description）為空白的列才是欄位對齊的正常列，
--           描述有內容的列是欄位錯位，從分析中排除。


-- 匯入後的總筆數
SELECT COUNT(*) AS total_rows
FROM dataco;


-- 清理前，各交付狀態各有幾筆
SELECT "Delivery Status", COUNT(*) AS orders_count
FROM dataco
GROUP BY "Delivery Status"
ORDER BY orders_count DESC;


-- 日期是否正常 × 商品描述是否空白，交叉分類
SELECT
  CASE WHEN "order date (DateOrders)" LIKE '%/2015 %'
         OR "order date (DateOrders)" LIKE '%/2016 %'
         OR "order date (DateOrders)" LIKE '%/2017 %'
         OR "order date (DateOrders)" LIKE '%/2018 %'
       THEN 'normal_date' ELSE 'odd_date' END AS date_type,
  CASE WHEN "Product Description" IS NULL OR TRIM("Product Description") = ''
       THEN 'desc_empty' ELSE 'desc_filled' END AS desc_type,
  COUNT(*) AS rows_count
FROM dataco
GROUP BY date_type, desc_type;


-- 清理：排除欄位錯位的列，建立 dataco_clean，並核對保留與排除的筆數
CREATE VIEW IF NOT EXISTS dataco_clean AS
SELECT * FROM dataco
WHERE "Product Description" IS NULL OR TRIM("Product Description") = '';

SELECT
  (SELECT COUNT(*) FROM dataco) AS raw_rows,
  (SELECT COUNT(*) FROM dataco_clean) AS kept_rows,
  (SELECT COUNT(*) FROM dataco) - (SELECT COUNT(*) FROM dataco_clean) AS removed_rows;


-- 清理後，各交付狀態筆數與準時交付率（分母含取消 / 不含取消）
SELECT
  COUNT(*) AS total_orders,
  SUM(CASE WHEN "Delivery Status" = 'Late delivery' THEN 1 ELSE 0 END) AS late,
  SUM(CASE WHEN "Delivery Status" = 'Advance shipping' THEN 1 ELSE 0 END) AS advance,
  SUM(CASE WHEN "Delivery Status" = 'Shipping on time' THEN 1 ELSE 0 END) AS on_time,
  SUM(CASE WHEN "Delivery Status" = 'Shipping canceled' THEN 1 ELSE 0 END) AS canceled,
  ROUND(100.0 * SUM(CASE WHEN "Delivery Status" IN ('Advance shipping', 'Shipping on time') THEN 1 ELSE 0 END)
        / COUNT(*), 2) AS otd_with_canceled,
  ROUND(100.0 * SUM(CASE WHEN "Delivery Status" IN ('Advance shipping', 'Shipping on time') THEN 1 ELSE 0 END)
        / SUM(CASE WHEN "Delivery Status" <> 'Shipping canceled' THEN 1 ELSE 0 END), 2) AS otd_without_canceled
FROM dataco_clean;


-- 清理後，各運送方式 × 交付狀態的筆數（延遲率由這張表計算）
SELECT "Shipping Mode", "Delivery Status", COUNT(*) AS orders_count
FROM dataco_clean
GROUP BY "Shipping Mode", "Delivery Status"
ORDER BY "Shipping Mode", "Delivery Status";


-- 清理後，各運送方式的平均預定天數、實際天數與平均延遲天數
SELECT "Shipping Mode",
       ROUND(AVG("Days for shipping (real)"), 2) AS avg_real,
       ROUND(AVG("Days for shipment (scheduled)"), 2) AS avg_scheduled,
       ROUND(AVG("Days for shipping (real)" - "Days for shipment (scheduled)"), 2) AS avg_delay
FROM dataco_clean
GROUP BY "Shipping Mode";


-- 重複檢查：明細列數、不重複明細編號、不重複訂單編號
SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT "Order Item Id") AS distinct_items,
       COUNT(DISTINCT "Order Id") AS distinct_orders
FROM dataco_clean;
