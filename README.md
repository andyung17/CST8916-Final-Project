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
