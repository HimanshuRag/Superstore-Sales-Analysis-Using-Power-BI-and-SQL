USE superstore_db;

SELECT * FROM superstore;


-- Q1) What percentage of total orders were shipped on the same date?


SELECT
    ROUND((COUNT(DISTINCT Order_ID) / (SELECT COUNT(DISTINCT Order_ID) AS total_orders FROM superstore)) * 100, 2) AS Same_Day_Shipping_Percentage
FROM
    superstore
WHERE
    Order_Date = Ship_Date;


-- Q2) Name top 3 customers with highest total value of orders?


SELECT
    Customer_Name,
    ROUND(SUM(sales), 3) AS TotalOrderValue
FROM
    superstore
GROUP BY
    Customer_Name
ORDER BY
    SUM(sales) DESC
LIMIT 3;


-- Q3) Find the top 5 items with the highest average sales per day?


-- Average sales per day = average of each day's total sales for the product.
-- AVG(sales) would average order lines instead, and a product can appear on more than one line on the same day.
SELECT
    Product_ID,
    ROUND(AVG(daily_sales), 3) AS Average_Sales
FROM (
    SELECT
        Product_ID,
        Order_Date,
        SUM(sales) AS daily_sales
    FROM
        superstore
    GROUP BY
        Product_ID,
        Order_Date
) daily_product_sales
GROUP BY
    Product_ID
ORDER BY
    Average_Sales DESC
LIMIT 5;


-- Q4) Write a query to find the average order value for each customer, and rank the customers by their average order value? 


-- Average order value = customer's total sales / customer's distinct orders.
-- AVG(sales) averages order lines, so customers with multi-line orders are understated.
 SELECT
    Customer_Name,
    ROUND(SUM(sales) / COUNT(DISTINCT Order_ID), 3) AS avg_order_value,
    DENSE_RANK() OVER (ORDER BY SUM(sales) / COUNT(DISTINCT Order_ID) DESC) AS sales_rank
FROM
    superstore
GROUP BY
    Customer_Name;


-- Q5) Give the name of customers who ordered highest and lowest orders from each city?


-- Compare orders, not order lines: first sum Sales to one value per Order_ID.
-- Match on the unrounded order value, and round only for display.
 WITH order_values AS (
    SELECT
        City,
        Order_ID,
        Customer_Name,
        SUM(Sales) AS order_value
    FROM
        superstore
    GROUP BY
        City,
        Order_ID,
        Customer_Name
),
cte AS (
    SELECT
        City,
        MAX(order_value) AS highest_order,
        MIN(order_value) AS lowest_order
    FROM
        order_values
    GROUP BY
        City
),
highest_orders AS (
    SELECT
        o.City,
        cte.highest_order,
        cte.lowest_order,
        o.Customer_Name
    FROM
        order_values o
    INNER JOIN
        cte ON o.City = cte.City
    WHERE
        o.order_value = cte.highest_order
),
lowest_orders AS (
    SELECT
        o.City,
        cte.highest_order,
        cte.lowest_order,
        o.Customer_Name
    FROM
        order_values o
    INNER JOIN
        cte ON o.City = cte.City
    WHERE
        o.order_value = cte.lowest_order
)
SELECT
    h.City,
    ROUND(h.highest_order, 4) AS highest_order,
    h.Customer_Name AS highest_order_customer,
    ROUND(l.lowest_order, 4) AS lowest_order,
    l.Customer_Name AS lowest_order_customer
FROM
    highest_orders h
INNER JOIN
    lowest_orders l ON h.City = l.City
ORDER BY
    h.City;


-- Q6) What is the most demanded sub-category in the west region?


-- "Most demanded" is about how often a sub-category is ordered, not its sales revenue.
-- The dataset has no Quantity column, so demand is counted as order lines.
SELECT
    Sub_Category,
    COUNT(*) AS total_quantity
FROM
    superstore
WHERE
    Region = 'West'
GROUP BY
    Sub_Category
ORDER BY
    total_quantity DESC
LIMIT 1;


-- Q7) Which order has the highest number of items? 


SELECT
    order_id,
    COUNT(order_id) AS num_item
FROM
    superstore
GROUP BY
    order_id
ORDER BY
    num_item DESC
LIMIT 1;


-- Q8) Which order has the highest cumulative value?


SELECT
    order_id,
    ROUND(SUM(sales), 3) AS order_value
FROM
    superstore
GROUP BY
    order_id
ORDER BY
    order_value DESC
LIMIT 1;


-- Q9) Which segment’s order is more likely to be shipped via first class?


-- "More likely" is a rate: share of the segment's orders shipped First Class.
-- A raw count favours the largest segment. Count distinct Order_ID so multi-line orders count once.
SELECT
    segment,
    COUNT(DISTINCT CASE WHEN ship_mode = 'First Class' THEN order_id END) AS num_of_ordr,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(
        COUNT(DISTINCT CASE WHEN ship_mode = 'First Class' THEN order_id END) * 100.0
        / COUNT(DISTINCT order_id),
        2
    ) AS first_class_pct
FROM
    superstore
GROUP BY
    segment
ORDER BY
    first_class_pct DESC;


-- Q10) Which city is least contributing to total revenue?


SELECT
    city,
    ROUND(SUM(sales), 3) AS TotalSales
FROM
    superstore
GROUP BY
    city
ORDER BY
    TotalSales ASC
LIMIT 1;


-- Q11) What is the average time for orders to get shipped after order is placed?


-- Average per order: averaging order lines gives orders with more lines extra weight.
SELECT
    AVG(ship_days) AS avg_ship_time
FROM (
    SELECT
        order_id,
        DATEDIFF(MIN(ship_date), MIN(order_date)) AS ship_days
    FROM
        superstore
    GROUP BY
        order_id
) order_ship_time;


/* Q12) Which segment places the highest number of orders from each state 
		and which segment places the largest individual orders from each state? */

        
-- Count distinct orders, not order lines.
-- The question also asks for the segment with the largest individual order in each state,
-- so each order is summed first and the two answers are returned side by side.
WITH order_values AS (
    SELECT
        state,
        segment,
        order_id,
        SUM(sales) AS order_value
    FROM
        superstore
    GROUP BY
        state,
        segment,
        order_id
),
cte AS (
    SELECT
        state,
        segment,
        COUNT(*) AS num_orders,
        RANK() OVER (PARTITION BY state ORDER BY COUNT(*) DESC) AS state_rank
    FROM
        order_values
    GROUP BY
        state,
        segment
),
largest_orders AS (
    SELECT
        state,
        segment,
        MAX(order_value) AS largest_order,
        RANK() OVER (PARTITION BY state ORDER BY MAX(order_value) DESC) AS value_rank
    FROM
        order_values
    GROUP BY
        state,
        segment
)
SELECT
    c.state,
    c.segment AS segment_with_most_orders,
    c.num_orders,
    l.segment AS segment_with_largest_order,
    ROUND(l.largest_order, 3) AS largest_order
FROM
    cte c
INNER JOIN
    largest_orders l ON c.state = l.state
WHERE
    c.state_rank = 1
    AND l.value_rank = 1
ORDER BY
    c.state,
    c.segment;


/* Q13) Find all the customers who individually ordered on 3 consecutive days 
		where each day’s total order was more than 50 in value?*/


-- "Each day's total" is the customer's sales for that day, so orders on the same day are added together.
-- date_diff = 1 only finds 2 consecutive days; 3 consecutive days need two successive gaps of 1 day.
WITH daily_orders AS (
    SELECT
        Customer_ID,
        Customer_Name,
        Order_Date,
        SUM(sales) AS day_value
    FROM
        superstore
    GROUP BY
        Customer_ID,
        Customer_Name,
        Order_Date
    HAVING
        SUM(sales) > 50
),
cte AS (
    SELECT
        Customer_ID,
        Customer_Name,
        Order_Date,
        DATEDIFF(Order_Date, LAG(Order_Date) OVER (PARTITION BY Customer_ID ORDER BY Order_Date ASC)) AS date_diff,
        DATEDIFF(Order_Date, LAG(Order_Date, 2) OVER (PARTITION BY Customer_ID ORDER BY Order_Date ASC)) AS date_diff_2
    FROM
        daily_orders
)
SELECT DISTINCT
    Customer_ID,
    Customer_Name
FROM
    cte
WHERE
    date_diff = 1
    AND date_diff_2 = 2;


-- Q14) Find the maximum number of days for which total sales on each day kept rising?


-- A rising streak is consecutive sales days where each day's total is higher than the day before.
-- Counting every later day with higher sales does not measure a streak.
 WITH sales_sequence AS (
    SELECT
        Order_Date,
        SUM(Sales) AS TotalSales,
        LAG(SUM(Sales)) OVER (ORDER BY Order_Date) AS prev_sales
    FROM
        superstore
    GROUP BY
        Order_Date
),
streak_flags AS (
    SELECT
        Order_Date,
        CASE
            WHEN TotalSales > prev_sales THEN 0
            ELSE 1
        END AS streak_break
    FROM
        sales_sequence
),
rising_days AS (
    SELECT
        Order_Date,
        SUM(streak_break) OVER (ORDER BY Order_Date) AS streak_id
    FROM
        streak_flags
)
SELECT
    MAX(rising_day_count) AS max_rising_days
FROM (
    SELECT
        streak_id,
        COUNT(*) AS rising_day_count
    FROM
        rising_days
    GROUP BY
        streak_id
) streaks;
