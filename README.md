## Rideau Canal Monitoring
The Rideau Canal Skateway is a mainstay attraction in the Ottawa-Gatineau area that many people like to experience in the winter time. However, we only want to allow visitors on the ice if it meets certain saftey retristrictions. This project collects real-time IoT telemetry data from simulated sensors at three locations (Dow's Lake, Fifth Avenue, and NAC) and informs whether the canal is safe to skate. The data is processed and analyzed and shown on a dashboard.  

## Student Information

**Student Name**: Andy Ung <br/>
**Student ID**: 041299387 <br/>

[Dashboard](https://github.com/andyung17/rideau-canal-dashboard)

[Sensor Simulation](https://github.com/andyung17/rideau-canal-sensor-simulation)

---

## Scenario Overview

### Problem Statement

We want to use data to know if the canal is safe to skate. The conditions can change or differ from different parts of the canal. It is important for the NCC to check the ice thickness and temperature without having to mnaually check to keep skaters safe.  

### System Objectives

The system handles real time data that comes from sensors to allow the NCC to know if the canal is safe to skate. 

- Simulates IoT sensors at three locations that measure ice thickness, surface temperature, snow accumulation and external temperature
- Processes the data in 5 minute windows from each location and has a saftey status
- Stores the data in Cosmos DB
- Stores and archives data in Azure Blob Storage
- Displays live status in a dashboard hosted on Azure App Service

---

## System Architecture

![Architectural diagram](./architecture/architecture.png)

### Data Flow
1. Python simulator sends data in a JSON format from each of the three locations every second. Example below from a sensor

```json
{
  "type": "object",
  "required": ["deviceId", "location", "timestamp", "iceThickness", "surfaceTemperature", "snowAccumulation", "externalTemperature"],
  "properties": {
    "deviceId": { "type": "string" },
    "location": { "type": "string", "enum": ["Dow's Lake", "Fifth Avenue", "NAC"] },
    "timestamp": { "type": "string", "format": "date-time" },
    "iceThickness": { "type": "number", "minimum": 0 },
    "surfaceTemperature": { "type": "number" },
    "snowAccumulation": { "type": "number", "minimum": 0 },
    "externalTemperature": { "type": "number" }
  }
}
```

2. Azure IoT Hub recieves the messages from the "devices" (simulator)
3. Stream Analytics groups the readings of the data into 5 minute windows for each location and finds the average, minimum, and maximum. Using some calculation, adds a safteyStatus.
4. Results are written to two different storage depending on purpose. CosmosDB will hold the live daata and Azure Blob Storage will hold archive data.
5. The Express app on the App Service will query CosmosDB for data
6. The dashboard in the browser uses two different endpoints `/api/latest` and `/api/history` every 30 seconds to update the status and metrics

### Azure Services

| Service | Role in this system |
| --- | --- |
| Azure IoT Hub | Receives sensor messages from the devices |
| Azure Stream Analytics | Aggregates readings into 5-minute windows and calculates safety status |
| Azure Cosmos DB | Stores the aggregated results the dashboard reads |
| Azure Blob Storage | Archives the results as historical data |
| Azure App Service | Hosts the Express API and the dashboard |

---

## Implementation Overview

### IoT Sensor Simulation

Python script that simulates three sensors from located at Dow's Lake, Fifth Avenue, and NAC. Readings are captured every 10 seconds and sent as a JSON that describes ice thickness, surface temperature, snow accumulation, and temeprature. A sensor class was created and used a starting configuration file to assign values to the object. Each subsequent reading was the previous value plus a small random step drawn from a bell curve (`random.gauss`), so values change gradually instead of jumping. These readings were sent to IoT hub with metrics being viewable in the dashboard.

![sensor logs](./setup/sensors.png)

Repository: https://github.com/andyung17/rideau-canal-sensor-simulation

### Azure IoT Hub configuration

IoT Hub `iothub-rideau-au` was a free tier that had three devices (`dows-lake`, `fifth-avenue`, `nac`). All of the devices had their own  connection string. A consumer group, `asa allowed Stream Analytics to read the messages.

![01-iot-hub-devices](./screenshots/01-iot-hub-devices.png)

###  Stream Analytics job

A job called `asa-rideau-canal` with 1 streaming unit was reading from the IoT Hub input `iothub-input`. It grouped  readings by location into 5-minute tumbling windows, calculates averages, minimums and maximums, amd assigns a safety status. It then takes the results and stores them into a CosmosDB and Azure Blob Storage

![03-stream-analytics-query](./screenshots/03-stream-analytics-query.png)

```sql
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
        CASE
            WHEN avgIceThickness >= 30 AND avgSurfaceTemperature <= -2 THEN 'Safe'
            WHEN avgIceThickness >= 25 AND avgSurfaceTemperature <= 0  THEN 'Caution'
            ELSE 'Unsafe'
        END AS safetyStatus
    FROM Aggregated
)

SELECT * INTO [cosmosdb-output] FROM Classified

SELECT * INTO [blob-output] FROM Classified

```

![04-stream-analytics-running](./screenshots/04-stream-analytics-running.png)

###  Cosmos DB setup
An account called `cosmos-rideau-au-be` with settings of serverless located in Belgium Central with a database named `RideauCanalDB` and container called `SensorAggregations`. The partition key was `/location`, and each document ID is `{location}-{window end time}`. The dashboard reads from this container to get the data and is efficient since location / likeminded data is in the same location.

![05-cosmos-db-data](./screenshots/05-cosmos-db-data.png)

###  Blob Storage configuration
A storage account called `strideaucanalau` with container `historical-data` was used to store historical data from Stream Analytics. T archived data was aggregated in the following format: JSON under `aggregations/{date}/{time}`. This grouped events together per day, under each hour (0-23)

![06-blob-storage-files](./screenshots/06-blob-storage-files.png)
![06-blob-storage-files-data](./screenshots/06-blob-storage-files-data.png)


### Web Dashboard
A Node.js and Express app that reads from Cosmos DB. The endpoint of `/api/latest` returns the newest window for each location with the overall status. The endpoint of `/api/history` returns the last hour for the charts. The frontend was built with HTML, CSS, JavaScript and Chart.js, with refreshes every 30 seconds.
https://github.com/andyung17/rideau-canal-dashboard

![07-dashboard-local](./screenshots/07-dashboard-local.png)

### Azure App Service deployment
The dashboard runs on a linux free plan in App Service plan located in Belgium-Central (Node 22 LTS), deployed from my GitHub repository. The Cosmos DB connection settings were stored as App Service application settings, so no secrets were in the live code. This allows anyone with the public IP to access the dashboard (while service is still running).

![08-dashboard-azure](./screenshots/08-dashboard-azure.png)

---

## Repository Links

[Final Project](https://github.com/andyung17/CST8916-Final-Project)

[Dashboard](https://github.com/andyung17/rideau-canal-dashboard)

[Sensor Simulation](https://github.com/andyung17/rideau-canal-sensor-simulation)

---

## Video Demonstration

🎥 [Watch Demo Video](https://youtu.be/l1tmc-kQ2jQ)

---

## Setup Instructions

**Prerequisites**: Have both the Dashboard and Sensor repos completed

Steps can be done in the portal or through the CLI

1. Login into Azure 
```
az login
```

2. Create a Resource Group

Create a resource group for the all resources and services

```
az group create --name rg-rideau-canal --location canadacentral
```

3. Create your IoT Hub and Devices

Pick a name for the hub, add it to the same resource group, and add the devices for each location.

```
$hub = "iothub-rideau-yourinitials"

az iot hub create --name $hub --resource-group rg-rideau-canal --sku F1 --partition-count 2

az iot hub device-identity create --hub-name $hub --device-id dows-lake
az iot hub device-identity create --hub-name $hub --device-id fifth-avenue
az iot hub device-identity create --hub-name $hub --device-id nac
```

4. Clone Simulator

Clone the simulator repo. 

[Sensor Simulation](https://github.com/andyung17/rideau-canal-sensor-simulation)

5. Add Connection Strings to the Simulators envrionment file

Each device gets its own connection string and add it to the  local `env` file for the `sensor-simulation` repo

```bash
cs() { az iot hub device-identity connection-string show --hub-name "$hub" --device-id "$1" --query connectionString -o tsv | tr -d '\r'; }

cat > .env <<EOF
DOWS_LAKE_CONNECTION_STRING=$(cs dows-lake)
FIFTH_AVENUE_CONNECTION_STRING=$(cs fifth-avenue)
NAC_CONNECTION_STRING=$(cs nac)
EOF
```

6. Run the Simulator

Run the simulator to start sending data from each device every 10 seconds. Install the dependencies and run the simulator file.

```bash
pip install -r requirements.txt
python sensor_simulator.py
```

7. Verify Messages are sent to IoT Hub

Verify the messages are being sent to the IoT hub from the three devices. Monitor -> Metrics to see if they are being recieved.

![metrics](./screenshots/02-iot-hub-metrics.png)

8. Create the Cosmos DB account

Create Cosmos DB to store the 5 minute aggregate of the data for the dashboard. Serverless is ideal here since weare using a small scale project

```bash
cosmos="cosmos-rideau-au-be"
az cosmosdb create --name "$cosmos" --resource-group rg-rideau-canal \
    --locations regionName=belgiumcentral --capabilities EnableServerless
```

9. Create the Cosmos DB containers

The container is where the is stored. We will use `location` as the partition key.   

```bash
az cosmosdb sql database create --account-name "$cosmos" \
    --resource-group rg-rideau-canal --name RideauCanalDB

az cosmosdb sql container create --account-name "$cosmos" \
    --resource-group rg-rideau-canal --database-name RideauCanalDB \
    --name SensorAggregations --partition-key-path "/location"
```

10. Create Storage Account

Storage account holds the historical data and archives it.

```bash
storage="strideaucanalau"
az storage account create --name "$storage" --resource-group rg-rideau-canal \
    --location canadacentral --sku Standard_LRS
```


11. Create the Blob Storage container

The historical data container receives the aggregated d ata from Stream Analytics

```bash
az storage container create --account-name "$storage" \
    --name historical-data --auth-mode key
```

12. Create a Stream Analytics Job

Create stream analytics to aggregate the data for the dashboard.

![alt text](./setup/streamanalytics.png)

13. Add Input to Stream Analytics

This allows the data from the IoT Hub to be analyzed by the Stream Analytics

![alt text](./setup/iot_input.png)

14. Add an Output

Connect Stream Analytics to CosmosDB and Azure Blob Storage for data to viewed for the dashboard and recording historical data.

![alt text](./setup/cosmosdb.png)

![alt text](./setup/blobstorage.png)

15. Add the Query to Stream Analytics

This query will be necessary to analyze the simulated data to then determine the saftey condition

```sql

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


```

16. Start Stream Analytics

Run stream analytics to enrich the data to include the saftey status

17. Check for Data

Check Azure Blob Storage and CosmosDB to see if the data exist in the containers

18. Create the App Service

Plan of F1 is free and provides hosting for the dashboard.

    ```bash
    app="rideau-canal-dashboard-au"
    az appservice plan create --name plan-rideau-canal --resource-group rg-rideau-canal \
      --sku F1 --is-linux --location belgiumcentral
    az webapp create --name "$app" --resource-group rg-rideau-canal \
      --plan plan-rideau-canal --runtime "NODE:22-lts"
    ```

19. Deploy from GitHub to App Service

In the Azure Portal, open the web app, go to **Deployment Center**, choose **GitHub** as the source, and select the dashboard repository and the `main` branch. Azure builds the app with `npm install` and redeploys it on every push. The `.env` file is never part of the repository, so the Cosmos DB key is not uploaded.

20. Configure Connections

The deployed app reads its settings from App Service application settings. Setup the connection string in the settings.

```bash
cosmos="cosmos-rideau-au-be"
az webapp config appsettings set --resource-group rg-rideau-canal --name "$app" -o none --settings \
    COSMOS_ENDPOINT="$(az cosmosdb show --name "$cosmos" --resource-group rg-rideau-canal --query documentEndpoint -o tsv | tr -d '\r')" \
    COSMOS_KEY="$(az cosmosdb keys list --name "$cosmos" --resource-group rg-rideau-canal --query primaryMasterKey -o tsv | tr -d '\r')" \
    COSMOS_DATABASE="RideauCanalDB" \
    COSMOS_CONTAINER="SensorAggregations"

az webapp restart --resource-group rg-rideau-canal --name "$app"
```

21. View the Dashboard

Look at the App Service URL to see the live dashboard. Can also look at the Express Endpoints to see if it works. 

```
https://rideau-canal-dashboard-au.azurewebsites.net
https://rideau-canal-dashboard-au.azurewebsites.net/api/health
```

22. Open the Dashboard

Go to App Service, and use the public IP to view the web application

---

## Results and Analysis

### Sample Outputs

Cosmos DB
```json
{
    "id": "Fifth Avenue-2026-12-09T23:50:00.0000000Z",
    "location": "Fifth Avenue",
    "windowEnd": "2026-12-09T23:50:00.0000000Z",
    "avgIceThickness": 26.85,
    "minIceThickness": 26.57,
    "maxIceThickness": 27.27,
    "avgSurfaceTemperature": -1.21,
    "minSurfaceTemperature": -2.05,
    "maxSurfaceTemperature": -0.62,
    "maxSnowAccumulation": 9.48,
    "avgExternalTemperature": -4.63,
    "readingCount": 30,
    "safetyStatus": "Caution",
    "_rid": "IqwHAIFasgA5AAAAAAAAAA==",
    "_self": "dbs/IqwHAA==/colls/IqwHAIFasgA=/docs/IqwHAIFasgA5AAAAAAAAAA==/",
    "_etag": "\"00004300-0000-6100-0000-6b19e92e0000\"",
    "_attachments": "attachments/",
    "_ts": 1796860206
}
```

Azure Storage Blob
```json
{"id":"NAC-2026-12-09T23:00:00.0000000Z","location":"NAC","windowEnd":"2026-12-09T23:00:00.0000000Z","avgIceThickness":31.54,"minIceThickness":31.2,"maxIceThickness":31.93,"avgSurfaceTemperature":-3.28,"minSurfaceTemperature":-3.88,"maxSurfaceTemperature":-2.66,"maxSnowAccumulation":5.07,"avgExternalTemperature":-5.99,"readingCount":30,"safetyStatus":"Safe"}
```

Dashboard Endpoint `/api/latest`
```json
{"mode":"cosmos","generatedAt":"2026-12-10T01:21:10.383Z","staleMinutes":15,"overallStatus":"Caution","locations":[{"id":"Dow's Lake-2026-12-10T00:25:00.0000000Z","location":"Dow's Lake","windowEnd":"2026-12-10T00:25:00.0000000Z","avgIceThickness":33.91,"minIceThickness":33.44,"maxIceThickness":34.6,"avgSurfaceTemperature":-4.95,"minSurfaceTemperature":-5.84,"maxSurfaceTemperature":-4.34,"maxSnowAccumulation":6.42,"avgExternalTemperature":-6.82,"readingCount":30,"safetyStatus":"Safe","ageMinutes":56,"stale":true,"offline":true},{"id":"Fifth Avenue-2026-12-10T00:25:00.0000000Z","location":"Fifth Avenue","windowEnd":"2026-12-10T00:25:00.0000000Z","avgIceThickness":26.89,"minIceThickness":26.56,"maxIceThickness":27.28,"avgSurfaceTemperature":-1.23,"minSurfaceTemperature":-2.12,"maxSurfaceTemperature":-0.51,"maxSnowAccumulation":9.1,"avgExternalTemperature":-4.03,"readingCount":30,"safetyStatus":"Caution","ageMinutes":56,"stale":true,"offline":true},{"id":"NAC-2026-12-10T00:25:00.0000000Z","location":"NAC","windowEnd":"2026-12-10T00:25:00.0000000Z","avgIceThickness":31.58,"minIceThickness":31.31,"maxIceThickness":31.74,"avgSurfaceTemperature":-2.93,"minSurfaceTemperature":-3.62,"maxSurfaceTemperature":-2.29,"maxSnowAccumulation":5.15,"avgExternalTemperature":-5.28,"readingCount":30,"safetyStatus":"Safe","ageMinutes":56,"stale":true,"offline":true}]}
```

### Data Analysis

Examining the average, minimum, and maxmimum thickness of ice between each sensor 

```sql
SELECT c.location, COUNT(1) AS windows,
       AVG(c.avgIceThickness) AS avgIce,
       MIN(c.minIceThickness) AS minIce,
       MAX(c.maxIceThickness) AS maxIce
FROM c GROUP BY c.location
```

CosmosDB Output: This shows that Dow's Lake during the simulation maintained the needed ice thickness during the collection period for SAFE. However, Fifth avenue data shows that it was always in the Caution territory for the ice thickness part of the check. Helpful in this situation to determine which location may drive or influence the saftey the most.  

```json
[
    {
        "location": "Fifth Avenue",
        "windows": 26,
        "avgIce": 26.928846153846152,
        "minIce": 26.09,
        "maxIce": 27.88
    },
    {
        "location": "NAC",
        "windows": 26,
        "avgIce": 31.505769230769225,
        "minIce": 30.65,
        "maxIce": 32.54
    },
    {
        "location": "Dow's Lake",
        "windows": 26,
        "avgIce": 34.00115384615385,
        "minIce": 32.99,
        "maxIce": 34.88
    }
]
```

### System Performance Observations

- The IoT hub received about 18 messages a minute
- The Azure Storage Blob recived data a bit after Cosmos documents
- During the session, hub received 1,157 messages. About 14% of the 8,000 limit
- All three devices were connected and sent messages to the Hub

![iothub](./setup/iothub.png)

- New data reached the dashboard **after** the window closes
- Stream Analytics held a steady 7% memory utilization 
- At the start it was around 13% CPU utilization
![streamanalyticsmetrics](./setup/graph.png)


---

## Challenges and Solutions

Command Issues
- **Challenge:** Had some issues running certain az commands when creating resources
- **Solution:** Switched to WSL and installed some libraries to run some of the `az` commands

Region Variance
- **Challenge:** Canada Central was not available for all cloud services/resources
- **Solution:** Had to change resources from Canada-central to Belgium-Central due to no capacity in that region

Node Deprecation
- **Challenge:** Tried using `Node 20` for the version for App Service, but was deprecated in Azure
- **Solution:** Changed versioning to `Node 22` without issues

Secrets deployed with the code
   - **Challenge:** `az webapp up` zips the whole project folder, so the local `.env` file with the Cosmos DB key was uploaded to the server.
   - **Solution:** Stored the Cosmos DB settings as App Service application settings and deployed from GitHub, where `.env` is excluded by `.gitignore`.

---

## AI Tool Disclosure
- **Tool:** Claude
- **Purpose:** Code generation, debugging
- **Extent:** Had AI help create the dashboards, sensors, queries, and give me the CLI commands to create Azure resources. Revisions/double checking with adequate comments was done/created to ensure all content was understood and correct

---

## References
- https://learn.microsoft.com/en-us/python/api/azure-iot-device/azure.iot.device.aio.iothubdeviceclient?view=azure-python
- https://learn.microsoft.com/en-us/azure/stream-analytics/blob-storage-azure-data-lake-gen2-output
- https://learn.microsoft.com/en-us/azure/cosmos-db/use-cases


---
