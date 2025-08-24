.PHONY: build-connect up down logs

# Kafka Connect URL
CONNECT_URL ?= http://localhost:8083

build-connect:
	docker buildx build --platform linux/amd64 -t dlt/kafka-connect:latest ./kafka-connect --load

up:
	docker compose up -d

down:
	docker compose down -v

prune:
	rm -rf ./kafka/data

logs:
	docker compose logs -f