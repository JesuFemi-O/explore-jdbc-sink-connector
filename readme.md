# Single-Node Debezium + Kafka Connect + Postgres (CDC POC)

A tiny, batteries-included setup that streams **five Postgres tables** via **Debezium Postgres Source** into Kafka, then lands them in **Postgres (analytics)** via **Confluent JDBC Sink** with **UPSERTs + hard deletes**.

We ship a **custom Kafka Connect image** (Debezium base + Confluent JDBC + PG driver). Build it once, then `docker compose up`.

```
.
├── multi-node/                 # placeholder (not the focus)
│   └── docker-compose.yml
└── single-node/                # <-- use this
    ├── connectors/            # source & sink connector configs
    │   ├── sink.json
    │   └── src.json
    ├── docker-compose.yml     # Kafka, Schema Registry, Connect, Postgres, UIs
    ├── kafka-connect/
    │   └── Dockerfile         # custom Connect image (build first)
    ├── makefile               # handy build / up / down
    ├── postgres/
    │   └── init.sql           # enables logical decoding, sets schema
    └── queries/
        ├── setup.sql          # creates 5 src tables
        └── seed.sql           # inserts/updates/deletes to exercise CDC
```

---

## What this demo shows

- **Source:** Debezium Postgres connector (WAL/CDC), schemaful JSON, envelope unwrapped.
- **Topics:** `src_accounts`, `src_sessions`, `src_subscriptions`, `src_invoices`, `src_payments`.
- **Sink:** Confluent JDBC Sink → **UPSERT by key** (`id`) + **hard deletes** (on tombstones).
- **No app producers needed.** The SQL scripts generate all events.

---

## Services & Ports

| Service            | Port (host) | Notes |
|--------------------|-------------|------|
| Kafka broker       | `29092`     | Bootstrap for clients (`PLAINTEXT_HOST`) |
| Schema Registry    | `8081`      | Used by the Connect worker (we override per-connector to JSON) |
| Kafka Connect REST | `8083`      | Register/view connectors |
| Kafka UI           | `8080`      | Topic browser |
| Redpanda Console   | `8084`      | Topic + Connect UI |
| Postgres (source)  | `5434`      | DB name: `inventory`, user/pass: `postgres/postgres` |

> Kafka internal listener is `kafka:9092` inside the docker network. Use `localhost:29092` from your host.

---

## Quick start (single-node)

> Requires Docker and (for the image build) Buildx. We build **linux/amd64** to ensure plugin compatibility.

```bash
cd single-node

# 1) Build the custom Connect image (Debezium + JDBC Sink + PG driver)
make build-connect

# 2) Start the stack
make up

# 3) Initialize Postgres schema
docker exec -it postgres psql -U postgres -d inventory -f /queries/setup.sql

# 4) Register the Debezium source + JDBC sink connectors
curl -s -X POST http://localhost:8083/connectors \
  -H 'Content-Type: application/json' --data @connectors/src.json 

# confirm connector have been deployed
curl http://localhost:8083/connectors  

# 5) Generate activity (inserts/updates/deletes)
docker exec -it postgres psql -U postgres -d inventory -f queries/seed.sql

# 6) with data in postgres now, deploy sink connector
curl -s -X POST http://localhost:8083/connectors \
  -H 'Content-Type: application/json' --data @connectors/sink.json
```

---

## Connectors (summary)

### Source — `single-node/connectors/src.json`
- Debezium Postgres CDC
- Topics: `src_*`
- Key: `id`
- Envelope unwrapped
- Deletes emit tombstones

### Sink — `single-node/connectors/sink.json`
- Confluent JDBC Sink
- UPSERT by `id`
- Hard deletes enabled
- Auto-create/evolve target tables

---

## Troubleshooting

- **Duplicates?** Drop target tables so JDBC Sink re-creates with PKs.
- **Deletes not working?** Check source unwrap + sink `delete.enabled` configs.
- **Plugins missing?** Always `make build-connect` before `make up`.

---

## Tear down / reset

```bash
make down
rm -rf single-node/kafka/data   # optional full reset
```

---

## Handy CURLs

```bash
# Register/Update source
curl -X PUT http://localhost:8083/connectors/pgsrc-5tables-schemaful/config \
  -H 'Content-Type: application/json' --data @single-node/connectors/src.json

# Register/Update sink
curl -X PUT http://localhost:8083/connectors/cj-jdbc-sink-src-5tables/config \
  -H 'Content-Type: application/json' --data @single-node/connectors/sink.json

# List plugins
curl http://localhost:8083/connector-plugins | jq
```