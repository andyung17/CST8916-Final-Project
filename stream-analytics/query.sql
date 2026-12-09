-- Rideau Canal Skateway: Stream Analytics query
--
-- Input:   [iothub-input]      IoT Hub, JSON readings every 10 s per device
-- Outputs: [cosmosdb-output]   Cosmos DB, RideauCanalDB / SensorAggregations
--          [blob-output]       Blob Storage, historical-data container
--
-- Step 1: group readings into 5-minute tumbling windows per location.
-- Step 2: add the document id and the safety status.
-- Step 3: send the same result to both outputs.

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
        CASE
            WHEN avgIceThickness >= 30 AND avgSurfaceTemperature <= -2 THEN 'Safe'
            WHEN avgIceThickness >= 25 AND avgSurfaceTemperature <= 0  THEN 'Caution'
            ELSE 'Unsafe'
        END AS safetyStatus
    FROM Aggregated
)

SELECT * INTO [cosmosdb-output] FROM Classified

SELECT * INTO [blob-output] FROM Classified
