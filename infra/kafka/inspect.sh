#!/usr/bin/env bash
# Inspecciona el estado del cluster: topicos (particiones, lider, ISR),
# configuraciones no por defecto y consumer groups (offsets y lag).
#   docker compose run --rm --entrypoint bash -v "$PWD/inspect.sh:/scripts/inspect.sh:ro" kafka-init /scripts/inspect.sh
set -euo pipefail

BOOTSTRAP="${BOOTSTRAP:-kafka-1:9092,kafka-2:9092,kafka-3:9092}"

echo "== Brokers =="
kafka-broker-api-versions --bootstrap-server "$BOOTSTRAP" | grep -E '^[^ ].*\(id:' || true

echo
echo "== Topicos =="
kafka-topics --bootstrap-server "$BOOTSTRAP" --describe --exclude-internal

for topico in bookings.events catalog.stock.events; do
  echo
  echo "== Configuracion de ${topico} =="
  kafka-configs --bootstrap-server "$BOOTSTRAP" --describe --entity-type topics --entity-name "$topico"
done

echo
echo "== Consumer groups (offset confirmado, ultimo offset y lag por particion) =="
kafka-consumer-groups --bootstrap-server "$BOOTSTRAP" --describe --all-groups || true

echo
echo "== Miembros de cada grupo (que instancia tiene cada particion) =="
kafka-consumer-groups --bootstrap-server "$BOOTSTRAP" --describe --all-groups --members --verbose || true
