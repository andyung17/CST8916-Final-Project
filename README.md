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

🎥 [Watch Demo Video]()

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

4. 

---

## Results and Analysis

---

## Challenges and Solutions

---

## AI Tool Disclosure
- **Tool:** Claude
- **Purpose:** Code generation, debugging
- **Extent:** Had AI help create the dashboards, sensors, and review my thought process in design and azure resource creations

---

## References

---
