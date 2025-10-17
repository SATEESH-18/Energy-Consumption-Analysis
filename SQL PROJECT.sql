CREATE DATABASE energy_consumption_analysis;
USE energy_consumption_analysis;

select * from consum_3;
select * from country_3;
select * from emission_3;
select * from gdp_3;
select * from population_3;
select * from production_3;
describe emission_3;

ALTER TABLE country_3 
CHANGE COLUMN Country country VARCHAR(255);

ALTER TABLE emission_3 
RENAME COLUMN `energy type` TO energy_type;

ALTER TABLE population_3 
CHANGE COLUMN countries country VARCHAR(255);


ALTER TABLE emission_3
RENAME COLUMN `per capita emission` To per_capita_emission;

ALTER TABLE gdp_3 
CHANGE COLUMN Country country VARCHAR(255);

#Data Analysis Questions
#General & Comparative Analysis
-- 1.What is the total emission per country for the most recent year available?

SELECT 
    country,
    year,
    SUM(emission) AS total_emission
FROM emission_3
WHERE year = (SELECT MAX(year) FROM emission_3)
GROUP BY country, year
order by total_emission desc;

-- 2.What are the top 5 countries by GDP in the most recent year?
SELECT 
    country,
    year,
    value
FROM gdp_3
WHERE year = (SELECT MAX(year) FROM gdp_3)
ORDER BY value DESC
LIMIT 5;

 -- 3.Compare energy production and consumption by country and year.
SELECT 
    p.country,
    p.year,
    SUM(p.production) AS total_production,
    SUM(c.consumption) AS total_consumption
FROM production_3 AS p
JOIN consum_3 AS c
    ON p.country = c.country
    AND p.year = c.year
GROUP BY p.country, p.year
ORDER BY total_production desc,total_consumption desc;


-- 4.Which energy types contribute most to emissions across all countries?

WITH energy_type AS (
    SELECT country,energy_type,SUM(emission) AS total_emission 
    FROM emission_3
    GROUP BY country, energy_type
),
ranking_energy_types AS (
    SELECT country,energy_type,total_emission,
        RANK() OVER (PARTITION BY country ORDER BY total_emission DESC) AS rn
    FROM energy_type
)
SELECT * 
FROM ranking_energy_types
WHERE rn = 1
ORDER BY total_emission DESC;


#Trend Analysis Over Time
-- 5.How have global emissions changed year over year?

WITH emissions_changed AS (
    SELECT year,SUM(emission) AS total_emission 
    FROM emission_3
    GROUP BY year
),
emissions_with_change AS (
	SELECT year,total_emission,
	total_emission - LAG(total_emission) OVER (ORDER BY year) AS change_from_previous_year,
	ROUND((total_emission - LAG(total_emission) OVER (ORDER BY year)) * 100.0 /
	LAG(total_emission) OVER (ORDER BY year), 2) AS pct_change
    FROM emissions_changed
)
SELECT * 
FROM emissions_with_change
ORDER BY year;

-- 6.What is the trend in GDP for each country over the given years?
WITH gdp_trend AS (
    SELECT Country,year,SUM(Value) AS total_value
    FROM gdp_3
    GROUP BY Country, year
),
find_trend AS (
    SELECT Country,year,total_value,
        ROUND(total_value - LAG(total_value) OVER(PARTITION BY Country ORDER BY year), 2) AS changed_value,
        ROUND((total_value - LAG(total_value) OVER(PARTITION BY Country ORDER BY year)) * 100.0 /
        LAG(total_value) OVER(PARTITION BY Country ORDER BY year),2) AS percentage_change
    FROM gdp_trend
)
SELECT * 
FROM find_trend
ORDER BY Country, year;

-- 7.How has population growth affected total emissions in each country?

SELECT * FROM population_3;

WITH population_growth AS (
    SELECT p.country,
        ROUND(SUM(p.value), 3) AS population_sum,
        SUM(e.emission) AS total_emission
    FROM population_3 AS p
    JOIN emission_3 AS e
        ON p.country = e.country
    GROUP BY p.country
)
SELECT * 
FROM population_growth
ORDER BY population_sum DESC;


-- 8.Has energy consumption increased or decreased over the years for major economies?

WITH total_consumption AS (
    SELECT country, year, SUM(consumption) AS total_consumption
    FROM consum_3
    GROUP BY country, year
),
yearly_change AS (
    SELECT country,year,total_consumption,
        total_consumption - LAG(total_consumption) OVER (PARTITION BY country ORDER BY year) 
        AS consumption_difference
    FROM total_consumption
)
SELECT country,year,total_consumption,consumption_difference,
    CASE
        WHEN consumption_difference > 0 THEN 'increased'
        WHEN consumption_difference < 0 THEN 'decreased'
        WHEN consumption_difference IS NULL THEN 'No previous year data'
        ELSE 'No difference'
    END AS relation
FROM yearly_change
WHERE country IN ('India','China','United States','Indonesia','Pakistan')
ORDER BY country, year;


-- 9.What is the average yearly change in emissions per capita for each country?

WITH change_emissions AS (
    SELECT country,year,per_capita_emission,
        per_capita_emission - LAG(per_capita_emission) OVER (PARTITION BY country ORDER BY year) AS emission_diff
    FROM emission_3
)
SELECT country,
    ROUND(AVG(emission_diff), 3) AS avg_yearly_change_per_capita
FROM change_emissions
WHERE emission_diff IS NOT NULL
GROUP BY country
ORDER BY avg_yearly_change_per_capita DESC;

#Ratio & Per Capita Analysis
-- 10.What is the emission-to-GDP ratio for each country by year?

WITH find_ratio AS (
    SELECT e.country,e.year,SUM(e.emission) AS total_emission,g.value AS gdp
    FROM emission_3 AS e
    JOIN gdp_3 AS g
      ON e.country = g.country AND e.year = g.year
    GROUP BY e.country, e.year, g.value
)
SELECT 
    country,year,ROUND(total_emission * 1.0 / gdp, 6) AS emission_to_gdp_ratio
FROM find_ratio
ORDER BY emission_to_gdp_ratio DESC;

-- 11.What is the energy consumption per capita for each country over the last decade
SELECT c.country,c.year,
    ROUND(SUM(c.consumption * 1.0) / SUM(pop.value), 4) AS energy_consumption_per_capita
FROM consum_3 AS c
JOIN population_3 AS pop
  ON c.country = pop.country AND c.year = pop.year
WHERE c.year BETWEEN 2015 AND 2025
GROUP BY c.country, c.year
ORDER BY energy_consumption_per_capita DESC;



-- 12.How does energy production per capita vary across countries?

SELECT p.country,
    ROUND(SUM(p.production * 1.0) / SUM(pop.value), 6) AS production_per_capita
FROM production_3 AS p
JOIN population_3 AS pop
  ON p.country = pop.country AND p.year = pop.year
GROUP BY p.country
ORDER BY production_per_capita DESC;

-- 13.Which countries have the highest energy consumption relative to GDP?

SELECT g.country,
    ROUND(SUM(g.value), 3) AS total_gdp,
    SUM(c.consumption) AS total_energy_consumption,
    ROUND(SUM(c.consumption) / SUM(g.value), 4) AS energy_per_gdp
FROM gdp_3 AS g
JOIN consum_3 AS c
  ON g.country = c.country AND g.year = c.year
GROUP BY g.country
ORDER BY energy_per_gdp DESC
LIMIT 5;


-- 14.What is the correlation between GDP growth and energy production growth?

WITH country_growth AS (
    SELECT p.country,p.year,
        SUM(p.production) AS total_production,
        SUM(gd.value) AS gdp,
        (SUM(gd.value) - LAG(SUM(gd.value)) OVER (PARTITION BY p.country ORDER BY p.year))
            / LAG(SUM(gd.value)) OVER (PARTITION BY p.country ORDER BY p.year) AS gdp_growth,
        (SUM(p.production) - LAG(SUM(p.production)) OVER (PARTITION BY p.country ORDER BY p.year))
            / LAG(SUM(p.production)) OVER (PARTITION BY p.country ORDER BY p.year) AS production_growth
    FROM production_3 p
    JOIN gdp_3 gd
        ON p.country = gd.country AND p.year = gd.year
    GROUP BY p.country, p.year
)
SELECT country,
    (COUNT(*) * SUM(gdp_growth * production_growth) - SUM(gdp_growth) * SUM(production_growth)) /
    (SQRT(COUNT(*) * SUM(POW(gdp_growth, 2)) - POW(SUM(gdp_growth), 2)) *
     SQRT(COUNT(*) * SUM(POW(production_growth, 2)) - POW(SUM(production_growth), 2))) AS correlation_gdp_production
FROM country_growth
WHERE gdp_growth IS NOT NULL AND production_growth IS NOT NULL
GROUP BY country
ORDER BY correlation_gdp_production DESC;


#Global Comparisons
-- 15.What are the top 10 countries by population and how do their emissions compare?
WITH latest_population AS (
    SELECT country, Value AS population
    FROM population_3
    WHERE year = (SELECT MAX(year) FROM population_3)
)
SELECT lp.country, lp.population AS latest_population,
    SUM(e.emission) AS total_emission
FROM latest_population AS lp
LEFT JOIN emission_3 AS e
  ON lp.country = e.country
GROUP BY lp.country, lp.population
ORDER BY lp.population DESC
LIMIT 10;

-- 16.Which countries have improved (reduced) their per capita emissions the most over the last decade?
select * from emission_3;
With yearly_emission as (
    SELECT country,year,
    SUM(per_capita_emission)
    AS total_per_capita
    FROM emission_3
    WHERE year IN (2020,2023)
    GROUP BY country,year
),
emission_diff AS (
    SELECT
      country,
      year,
      total_per_capita - LAG(total_per_capita)
      OVER (PARTITION BY country ORDER BY year)
      AS diff
	FROM yearly_emission
    )
    SELECT
	country
	FROM emission_diff
    WHERE diff < 0
    ORDER BY diff ASC;
    
    
    -- 17.What is the global share (%) of emissions by country?
SELECT country,SUM(emission) AS total_emission,
    ROUND(SUM(emission) / (SELECT SUM(emission) FROM emission_3) * 100, 2) AS global_share_percent
FROM emission_3
GROUP BY country
ORDER BY total_emission DESC;

-- 18.What is the global average GDP, emission, and population by year?
SELECT g.year,AVG(g.value) AS avg_gdp,
    AVG(e.emission) AS avg_emission,
    AVG(p.value) AS avg_population
FROM gdp_3 AS g

LEFT JOIN emission_3 AS e
    ON g.country = e.country
    AND g.year = e.year
LEFT JOIN population_3 AS p
    ON g.country = p.country
    AND g.year = p.year
GROUP BY g.year
ORDER BY g.year;