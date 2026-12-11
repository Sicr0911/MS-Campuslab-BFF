# Kafka en CampusLab

Kafka es la capa de **streaming y analítica** del sistema. Complementa a
RabbitMQ sin reemplazarlo:

| | RabbitMQ (`infra/mq`) | Kafka (esta carpeta) |
|---|---|---|
| Qué transporta | **Comandos** puntuales: "envía este email", "genera este voucher" | **Hechos** del dominio: "la reserva 42 pasó a APROBADA", "el stock del recurso 3 cambió" |
| Quién consume | Un solo consumidor por cola (`ms-campuslab-notify`) | Varios grupos independientes, cada uno con su copia (`audit-svc`, `report-svc`) |
| Qué pasa al consumir | El mensaje se elimina de la cola | El mensaje queda retenido y se puede **releer** (reconstruir KPIs, auditar) |
| Fallos | DLQ por cola (`q.cmd.*.dlq`) | DLT por tópico y grupo (`*.audit-svc.DLT`, `*.report-svc.DLT`) |

Bookings publica cada transición en los dos sistemas, por caminos separados:
el comando a RabbitMQ (por el outbox `OUTBOX_RABBIT`) y el hecho a Kafka
(`ReservaKafkaEventPublisher`, después del commit). Si Kafka se cae, las
notificaciones siguen funcionando, y al revés.

```
                       ┌──────────── RabbitMQ (comandos) ───────────► ms-campuslab-notify
ms-campuslab-bookings ─┤
                       └─ bookings.events ──┬─ group audit-svc  ──► ms-campuslab-audit  (timeline)
                                            └─ group report-svc ──► ms-campuslab-report (KPIs)
ms-campuslab-catalog ─── catalog.stock.events ── group audit-svc ──► ms-campuslab-audit  (historial de stock)
                    └─── RabbitMQ (alerta stock agotado) ─────────► ms-campuslab-notify
ms-campuslab-kafka-admin ── AdminClient ──► gestión de tópicos, configs y consumer groups
```

## Tópicos

| Tópico | Productor | Consumidores (grupo) | Part. | Réplicas | Configuración | Por qué |
|---|---|---|---|---|---|---|
| `bookings.events` | bookings | audit-svc, report-svc | 3 | 3 | `cleanup.policy=delete`, `retention.ms=7 días`, `min.insync.replicas=2` | Es un historial de eventos: importa cada transición, no solo la última. 7 días alcanzan para reconstruir report/audit reseteando offsets. |
| `catalog.stock.events` | catalog | audit-svc | 3 | 3 | `cleanup.policy=compact`, `min.compaction.lag.ms=1 h`, `segment.ms=1 día`, `min.insync.replicas=2` | Es un *changelog* del stock: Kafka conserva siempre el último valor de cada recurso (key), así el tópico no crece sin límite y un consumidor nuevo puede reconstruir el stock actual. El *lag* mínimo de 1 h garantiza que audit vea todos los cambios intermedios. |
| `bookings.events.audit-svc.DLT` | audit (error handler) | — | 1 | 3 | `retention.ms=14 días` | Mensajes que audit no pudo procesar. |
| `bookings.events.report-svc.DLT` | report (error handler) | — | 1 | 3 | `retention.ms=14 días` | Ídem para report. |
| `catalog.stock.events.audit-svc.DLT` | audit (error handler) | — | 1 | 3 | `retention.ms=14 días` | Ídem para el historial de stock. |

* **Key** = id de la reserva o del recurso: todos los eventos de una misma
  entidad van a la misma partición, por lo que Kafka garantiza su orden.
* **3 réplicas + `min.insync.replicas=2` + `acks=all`**: una escritura
  confirmada existe en al menos 2 brokers; el cluster tolera la caída de 1.
* Los mismos valores están declarados en el código (`NewTopic` en
  `KafkaProducerConfig` de bookings y catalog, y en `KafkaConsumerConfig` de
  audit y report) y en [`create-topics.sh`](create-topics.sh).

## Consumer groups

* **Fan-out entre servicios**: `audit-svc` y `report-svc` son grupos
  distintos, así que **cada uno recibe todos** los eventos de
  `bookings.events` y avanza a su propio ritmo (si report se cae, audit
  sigue al día y report retoma desde su último offset).
* **Balanceo dentro de un servicio**: cada listener corre con
  `concurrency: 3` (un consumidor por partición). Si se levantan más
  instancias del mismo servicio, Kafka reparte las 3 particiones entre todas
  (`CooperativeStickyAssignor`: el rebalanceo no detiene a las demás).
* `enable-auto-commit: false` + `ack-mode: record`: el offset se confirma
  recién cuando el mensaje se procesó (o se mandó a la DLT).

## Manejo de errores en los consumidores

1. El JSON se convierte a un **DTO tipado** y se valida con Bean Validation
   (`EventParser`). Si no cumple el contrato → `EventoInvalidoException`:
   **sin reintentos**, directo a la DLT (reintentar no lo arregla).
2. Otros errores (ej. Oracle no disponible) → **3 reintentos** con backoff
   exponencial (1 s, 2 s, 4 s), cada uno registrado en el log con
   tópico/partición/offset.
3. Agotados los reintentos → se publica en la **DLT** con los headers
   `kafka_dlt-*` (tópico, partición, offset y excepción original), y el
   consumo del resto del tópico continúa.
4. Idempotencia: audit descarta eventos con un `eventId` ya registrado
   (constraint `UNIQUE`); report solo aplica un evento si es más nuevo que
   el último aplicado a esa reserva.

## Levantar el cluster

El cluster ([`docker-compose.yml`](docker-compose.yml)) tiene:

| Servicio | Cantidad | Rol |
|---|---|---|
| `zookeeper-1..3` | 3 nodos | Ensemble Zookeeper (`ZOOKEEPER_SERVERS`): guarda los metadatos del cluster y elige al controller. Con 3 nodos mantiene quórum (2 de 3) si cae uno. |
| `kafka-1..3` | 3 brokers | Almacenan las particiones (3 réplicas por tópico). Se conectan a los 3 Zookeeper (`KAFKA_ZOOKEEPER_CONNECT`). |
| `kafka-init` | 1 (se ejecuta una vez) | Crea los tópicos de la tabla de arriba ([`create-topics.sh`](create-topics.sh)). |

```bash
cd infra/kafka
docker compose up -d                              # 3 Zookeeper + 3 brokers + kafka-init (tópicos)
docker compose ps                                 # los 6 nodos en estado "healthy"
for n in 1 2 3; do docker exec zookeeper-$n bash -c 'exec 3<>/dev/tcp/localhost/2181; echo srvr >&3; grep Mode <&3'; done   # 1 leader + 2 follower
docker compose logs kafka-init                    # tópicos creados y su descripción
docker compose -f docker-compose.ui.yml up -d     # Kafka-UI en http://localhost:8090 (admin / admin_dev)
```

Microservicios en local:

```bash
KAFKA_BOOTSTRAP_SERVERS=localhost:29092,localhost:29093,localhost:29094
```

En `ec2-kafka`, antes de `docker compose up -d`:

```bash
export KAFKA_EXTERNAL_HOST=<IP privada de ec2-kafka>   # lo que anuncian los brokers
```

y en el `.env` de `ec2-apps`:
`KAFKA_BOOTSTRAP_SERVERS=<ip-privada>:29092,<ip-privada>:29093,<ip-privada>:29094`
(abrir 29092-29094 en el Security Group, solo desde `ec2-apps`). El cluster
completo usa ~2,5 GB de RAM: alcanza en una `t3.medium`.

## Administrar e inspeccionar

**Scripts** (replicables, se pueden volver a ejecutar):

```bash
docker compose run --rm kafka-init               # crea lo que falte y reaplica las configs
docker compose run --rm --entrypoint bash \
  -v "$PWD/inspect.sh:/scripts/inspect.sh:ro" kafka-init /scripts/inspect.sh   # tópicos, configs, grupos y lag
```

**API de `ms-campuslab-kafka-admin`** (rol Admin, vía BFF `/api/admin/kafka`):

| Método | Ruta | Qué hace |
|---|---|---|
| GET | `/cluster` | Brokers y controller |
| GET | `/topics` | Lista de tópicos (particiones, réplicas) |
| GET | `/topics/{name}` | Particiones (líder, réplicas, ISR) y configuración efectiva |
| POST | `/topics` | Crea un tópico: `{"name":"x","partitions":3,"replicationFactor":3,"configs":{"retention.ms":"86400000"}}` |
| PUT | `/topics/{name}/configs` | Modifica configs: `{"configs":{"retention.ms":"172800000","min.insync.replicas":null}}` (`null` = volver al default) |
| PUT | `/topics/{name}/partitions` | Aumenta particiones: `{"totalPartitions":6}` |
| DELETE | `/topics/{name}` | Elimina un tópico (los internos `__*` están protegidos) |
| GET | `/consumer-groups` | Lista de grupos, estado y cantidad de miembros |
| GET | `/consumer-groups/{id}` | Miembros, particiones asignadas, offsets y **lag** |
| POST | `/consumer-groups/{id}/reset-offsets` | `{"topic":"bookings.events","strategy":"EARLIEST"}` reprocesa todo (el grupo debe estar detenido) |
| DELETE | `/consumer-groups/{id}` | Elimina un grupo vacío |

**Kafka-UI** permite lo mismo de forma visual: ver mensajes de un tópico
(incluidas las DLT), crear/borrar tópicos, editar configuraciones y revisar
o resetear offsets de los consumer groups.
