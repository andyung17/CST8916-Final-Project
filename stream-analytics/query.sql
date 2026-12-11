-- Finds aggregated values of the data collected from the sensors
WITH Aggregated AS (
    SELECT
        location,
        System.Timestamp() AS windowEnd,
        ROUND(AVG(iceThickness), 2)         AS avgIceThickness,
        MIN(iceThickness)                   AS minIceThickness,
        MAX(iceThickness)                   AS maxIceThickness,
        ROUND(AVG(surfaceTemperature), 2)   AS avgSurfaceTemperature,
        MIN(surfaceTemperature)             AS minSurfaceTemperature,
        MAX(surfaceTemperature)             AS maxSurfaceTemperature,
        MAX(snowAccumulation)               AS maxSnowAccumulation,
        ROUND(AVG(externalTemperature), 2)  AS avgExternalTemperature,
        COUNT(*)                            AS readingCount
    FROM [iothub-input] TIMESTAMP BY [timestamp]
    GROUP BY location, TumblingWindow(minute, 5)
),

-- Used to classify / assign a new value for saftey status based on averages
Classified AS (
    SELECT
        -- Document id: {location}-{window end timestamp}
        CONCAT(location, '-', CAST(windowEnd AS nvarchar(max))) AS id,
        location,
        windowEnd,
        avgIceThickness,
        minIceThickness,
        maxIceThickness,
        avgSurfaceTemperature,
        minSurfaceTemperature,
        maxSurfaceTemperature,
        maxSnowAccumulation,
        avgExternalTemperature,
        readingCount,
        -- calculating the new saftey status
        CASE
            WHEN avgIceThickness >= 30 AND avgSurfaceTemperature <= -2 THEN 'Safe'
            WHEN avgIceThickness >= 25 AND avgSurfaceTemperature <= 0  THEN 'Caution'
            ELSE 'Unsafe'
        END AS safetyStatus
    FROM Aggregated
)

-- writing the output to both storages 
SELECT * INTO [cosmosdb-output] FROM Classified

SELECT * INTO [blob-output] FROM Classified
