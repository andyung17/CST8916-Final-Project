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

---

## Challenges and Solutions
- Had some issues running the commands, switched to WSL and installed some libraries to run some of the `az` commands
- Had to change resources from Canada-central to belgium-central due to no capacity in that region

---

## AI Tool Disclosure
- **Tool:** Claude
- **Purpose:** Code generation, debugging
- **Extent:** Had AI help create the dashboards, sensors, and give me the CLI commands to create Azure resources. It also reviewed my thought process in design. Final Project `README` was written by me with the other two `READMEs` being written by the AI tool

---

## References

---
