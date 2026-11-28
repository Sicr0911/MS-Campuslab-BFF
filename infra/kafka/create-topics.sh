#!/usr/bin/env bash
# Crea (si no existen) los topicos de CampusLab y les aplica su configuracion.
# Idempotente: --if-not-exists al crear y kafka-configs --alter al final, asi
# que volver a ejecutarlo deja el cluster en el estado declarado aqui.
#
# Mismos valores que declaran los microservicios con NewTopic
# (campuslab.kafka.topic.* en bookings y catalog, DLT en audit y report).
set -euo pipefail

BOOTSTRAP="${BOOTSTRAP:-kafka-1:9092,kafka-2:9092,kafka-3:9092}"
REPLICAS="${REPLICAS:-3}"
MIN_ISR="${MIN_ISR:-2}"

SIETE_DIAS=604800000
CATORCE_DIAS=1209600000
UNA_HORA=3600000
UN_DIA=86400000

crear() {
  local topico="$1" particiones="$2" configs="$3"
  echo ">> ${topico} (particiones=${particiones}, replicas=${REPLICAS})"
  kafka-topics --bootstrap-server "$BOOTSTRAP" --create --if-not-exists \
    --topic "$topico" --partitions "$particiones" --replication-factor "$REPLICAS"
  # Reaplica la configuracion aunque el topico ya existiera
  kafka-configs --bootstrap-server "$BOOTSTRAP" --alter \
    --entity-type topics --entity-name "$topico" --add-config "$configs"
}

# Historial del ciclo de vida de las reservas (productor: bookings;
# consumidores: audit-svc y report-svc). Se borra por antiguedad.
crear bookings.events 3 \
  "cleanup.policy=delete,retention.ms=${SIETE_DIAS},min.insync.replicas=${MIN_ISR}"

# Changelog del stock de cada recurso (productor: catalog; consumidor:
# audit-svc). Compactado: Kafka conserva el ultimo evento por recurso.
crear catalog.stock.events 3 \
  "cleanup.policy=compact,min.compaction.lag.ms=${UNA_HORA},segment.ms=${UN_DIA},min.insync.replicas=${MIN_ISR}"

# Dead-letter topics: una por topico y consumer group. Retencion larga para
# poder revisar y reprocesar los mensajes que fallaron.
for dlt in bookings.events.audit-svc.DLT bookings.events.report-svc.DLT catalog.stock.events.audit-svc.DLT; do
  crear "$dlt" 1 "cleanup.policy=delete,retention.ms=${CATORCE_DIAS}"
done

echo
echo "== Topicos del cluster =="
kafka-topics --bootstrap-server "$BOOTSTRAP" --describe --exclude-internal
