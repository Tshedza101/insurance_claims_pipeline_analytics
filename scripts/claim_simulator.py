"""Optional: sends live first-notification-of-loss (FNOL) events to a Fabric Eventstream
(Custom endpoint source).   pip install azure-eventhub
Fill CONN_STR and ENTITY locally and never commit them.
"""
import json, random, time
from datetime import datetime, timezone
from azure.eventhub import EventHubProducerClient, EventData

CONN_STR = "<paste Eventstream connection string>"
ENTITY = "<paste Event hub name>"
TYPES = ["Accident", "Theft", "Windscreen", "Burglary", "Fire", "Storm Damage", "Water Damage", "Hijacking"]

producer = EventHubProducerClient.from_connection_string(CONN_STR, eventhub_name=ENTITY)
n = 0
with producer:
    while True:
        batch = producer.create_batch()
        for _ in range(3):
            n += 1
            batch.add(EventData(json.dumps({
                "ClaimId": 900000 + n,
                "Timestamp": datetime.now(timezone.utc).isoformat(),
                "PolicyId": random.randint(10001, 15000),
                "BranchId": random.randint(1, 5),
                "ClaimType": random.choice(TYPES),
                "EstimatedAmount": round(random.lognormvariate(10.0, 1.0), 2)})))
        producer.send_batch(batch)
        time.sleep(3)
