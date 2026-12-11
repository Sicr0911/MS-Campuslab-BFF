# Matriz de funcionalidades – CampusLab

Alcance del proyecto y estado de cada funcionalidad, con el microservicio
responsable y una evidencia verificable. Las rutas de endpoint son las que
expone cada microservicio; desde el frontend se consumen a través del BFF
(`ms-campuslab-bff`), que reenvía por prefijo (ver `GatewayConfig`).

**Estados:** ✅ Implementada · 🟡 Parcial · ❌ No implementada

> Columna **Commit / PR**: **EP3** = commit de esta entrega (rama
> `ep3/entrega`, ver [Pull Requests](#pull-requests-de-la-entrega));
> **main** = la funcionalidad ya existía en `main` antes de la EP3 y se
> enlaza el commit vigente de esa rama.

## Repositorios

| Componente | Repositorio |
|---|---|
| Frontend (Angular + MSAL) | https://github.com/TomasZamora10/Front-CampusLab |
| BFF / API Gateway | https://github.com/Sicr0911/MS-Campuslab-BFF |
| Catálogo | https://github.com/TomasZamora10/ms-campuslab-catalog |
| Reservas | https://github.com/Sicr0911/MS-Campuslab-Bookings |
| Notificaciones (consumidor RabbitMQ) | https://github.com/Sicr0911/ms-campuslab-notify |
| Administrador RabbitMQ | https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin |
| Auditoría (consumidor Kafka) | https://github.com/Sicr0911/ms-campuslab-audit |
| Reportes / KPIs (consumidor Kafka) | https://github.com/Sicr0911/ms-campuslab-report |
| Administrador Kafka | https://github.com/Sicr0911/ms-campuslab-kafka-admin |

## Mensajería: qué va por RabbitMQ y qué por Kafka

| Flujo | Broker | Productor → Consumidor | Motivo |
|---|---|---|---|
| Notificación email/push al estudiante | **RabbitMQ** (`cmd.direct` / `email.send` → `q.cmd.email`) | bookings → notify | Tarea asíncrona (comando) con ACK manual y DLQ |
| Ticket de preparación para el técnico | **RabbitMQ** (`cmd.direct` / `prep.ticket` → `q.cmd.prep`) | bookings → notify | Ídem |
| Documento PDF: vale de retiro / acta de devolución | **RabbitMQ** (`cmd.direct` / `voucher.gen` → `q.cmd.voucher`) | bookings → notify | Ídem |
| Alerta de stock agotado | **RabbitMQ** (`cmd.topic` / `email.*` → `q.cmd.email`) | catalog → notify | Alerta interna asíncrona |
| Mensajes fallidos de las tres colas | **RabbitMQ** (`cmd.dlx` → `q.cmd.*.dlq`) | broker (dead-lettering) | `basicNack(requeue=false)` |
| Historial de eventos de reservas (auditoría, KPIs) | Kafka (`bookings.events`) | bookings → audit, report | Log de eventos reproducible, varios consumidores |
| Historial de cambios de stock | Kafka (`catalog.stock.events`, compactado) | catalog → audit | *Changelog* del stock por recurso |
| Eventos que un consumidor no pudo procesar | Kafka (`*.audit-svc.DLT`, `*.report-svc.DLT`) | error handler de audit / report | Reintentos agotados o contrato inválido |

Las tareas asíncronas evaluadas (notificaciones, tickets y documentos)
pasan **exclusivamente por RabbitMQ**. Kafka solo transporta el historial
de eventos que leen auditoría y reportes.

## Matriz

| # | Funcionalidad | Estado | Microservicio | Evidencia verificable | Commit / PR |
|---|---|---|---|---|---|
| **Seguridad y acceso** |||||
| 1 | Login con Azure AD (MSAL) y rutas protegidas | ✅ | Front-CampusLab | `src/app/app.routes.ts` (`MsalGuard`) | main [a7d6307](https://github.com/TomasZamora10/Front-CampusLab/commit/a7d6307) |
| 2 | Validación de JWT de Azure AD (issuer + audience) y roles | ✅ | ms-campuslab-bff | `SecurityConfig`, `AudienceValidator`, `AzureAdJwtAuthenticationConverter` | main [6217da6](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/6217da6) |
| 3 | Enrutamiento del BFF hacia los microservicios | ✅ | ms-campuslab-bff | `GatewayConfig`: `/api/catalog/**`, `/api/bookings/**`, `/api/audit/**`, `/api/report/**`, `/api/admin/rabbitmq/**`, `/api/admin/kafka/**` | main [6217da6](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/6217da6) |
| 4 | Autorización por rol en cada microservicio y en el frontend (App Roles de Azure AD normalizados: `Admin` → `ADMIN`) | ✅ | todos los backend, Front-CampusLab | `@PreAuthorize` en los controllers; `SecurityConfig#normalizarRol` en cada microservicio; `AuthService` del front; `SecurityConfigTest` | main (cada repo); EP3 [2db5135](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/2db5135), [b4f06b3](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/b4f06b3), [9c5b6e0](https://github.com/Sicr0911/ms-campuslab-audit/commit/9c5b6e0), [a1e565b](https://github.com/Sicr0911/ms-campuslab-report/commit/a1e565b), [476fbf9](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/476fbf9), [1f20537](https://github.com/Sicr0911/ms-campuslab-kafka-admin/commit/1f20537), [9579c49](https://github.com/TomasZamora10/Front-CampusLab/commit/9579c49) |
| **Catálogo** |||||
| 5 | Listar / ver recursos (salas, equipos) | ✅ | ms-campuslab-catalog | `GET /api/catalog/resources`, `GET /api/catalog/resources/{id}` | main [863dff8](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/863dff8) |
| 6 | Crear recurso | ✅ | ms-campuslab-catalog | `POST /api/catalog/resources` | main [863dff8](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/863dff8) |
| 7 | Actualizar stock / cupo con validación | ✅ | ms-campuslab-catalog | `PUT /api/catalog/resources/{id}` (`@Valid StockUpdateRequest`) | main [863dff8](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/863dff8) |
| 8 | Alerta de stock agotado por RabbitMQ | ✅ | ms-campuslab-catalog → ms-campuslab-notify | `PUT /api/catalog/resources/{id}` con stock 0 → `cmd.topic` / `email.stock-agotado` → binding `email.*` (`RabbitMqConfig#emailAlertBinding`) → `q.cmd.email`; `MsCampuslabCatalogApplicationTests`, `EmailNotificationListenerTest` | EP3 [9a9c689](https://github.com/Sicr0911/ms-campuslab-notify/commit/9a9c689), [4b620ad](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/4b620ad), [f049f35](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/f049f35) |
| **Reservas** |||||
| 9 | Crear, ver y listar reservas con filtros y paginación; el Estudiante solo ve las suyas | ✅ | ms-campuslab-bookings | `POST /api/bookings`, `GET /api/bookings/{id}` (403 si es ajena), `GET /api/bookings?estado=&recursoId=&page=` (filtro por solicitante forzado para Estudiante) | main [af70394](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/af70394) |
| 10 | Máquina de estados y regla crítica (EN_USO solo si fue APROBADA por TECNICO/ADMIN) | ✅ | ms-campuslab-bookings | `PUT /api/bookings/{id}/status` → 409; `ReservaServiceImplTest`; constraint `CK_RESERVAS_EN_USO_REQ_APROB` | main [af70394](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/af70394) |
| 10b | El Estudiante solo cancela sus propias reservas, con justificación obligatoria (mín. 10 caracteres) | ✅ | ms-campuslab-bookings, Front-CampusLab | `ReservaServiceImpl#validarPermisosDelEstudiante`; `ReservaServiceImplTest`; página "Mis reservas" | EP3 |
| 11 | Verificación de stock contra catálogo antes de aprobar | ✅ | ms-campuslab-bookings | `CatalogClientImpl` | main [af70394](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/af70394) |
| 12 | Publicación de comandos asíncronos a RabbitMQ, sin pérdida si el broker cae (outbox transaccional + publisher confirms) | ✅ | ms-campuslab-bookings | `ReservaEventPublisher` → tabla `OUTBOX_RABBIT` (V2) → `OutboxRelay` → `cmd.direct` (`email.send`, `prep.ticket`, `voucher.gen`); `ReservaEventPublisherTest`, `OutboxRelayTest` | main [af70394](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/af70394); EP3 [3c39975](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/3c39975) |
| 13 | Publicación del historial de eventos a Kafka | ✅ | ms-campuslab-bookings | `ReservaKafkaEventPublisher` → `bookings.events` | main [af70394](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/af70394) |
| **Notificaciones, tickets y documentos (RabbitMQ)** |||||
| 14 | Consumidor de notificaciones email/push | ✅ | ms-campuslab-notify | `notificacion/EmailNotificationListener` (`@RabbitListener`, `q.cmd.email`) | EP3 [9a9c689](https://github.com/Sicr0911/ms-campuslab-notify/commit/9a9c689), [2232be6](https://github.com/Sicr0911/ms-campuslab-notify/commit/2232be6) |
| 15 | Consumidor de tickets de preparación | ✅ | ms-campuslab-notify | `preparacion/PreparationTicketListener` (`@RabbitListener`, `q.cmd.prep`) | EP3 [9a9c689](https://github.com/Sicr0911/ms-campuslab-notify/commit/9a9c689), [2232be6](https://github.com/Sicr0911/ms-campuslab-notify/commit/2232be6) |
| 16 | Consumidor de generación de documentos (vale / acta) | 🟡 | ms-campuslab-notify | `documento/VoucherGenerationListener` (`q.cmd.voucher`); el PDF se simula con un log, no se genera un archivo | EP3 [9a9c689](https://github.com/Sicr0911/ms-campuslab-notify/commit/9a9c689), [2232be6](https://github.com/Sicr0911/ms-campuslab-notify/commit/2232be6) |
| 17 | ACK explícito (modo manual) | ✅ | ms-campuslab-notify | `acknowledge-mode: manual`; `basicAck` / `basicNack` en `ConsumidorConAck`; `ConsumidorConAckTest` | EP3 [9a9c689](https://github.com/Sicr0911/ms-campuslab-notify/commit/9a9c689), [2232be6](https://github.com/Sicr0911/ms-campuslab-notify/commit/2232be6) |
| 18 | DLQ y registro del fallo en logs, con errores recuperables (1 reintento) vs no recuperables (DLQ directo) | ✅ | ms-campuslab-notify | `ConsumidorConAck` + `MensajeInvalidoException`: `basicNack(requeue=true)` en el primer fallo transitorio, `basicNack(requeue=false)` → `cmd.dlx` → `q.cmd.*.dlq` si es no recuperable o ya reentregado; `log.error` con cola, DLQ, motivo y cuerpo; política en el README de notify | EP3 [9a9c689](https://github.com/Sicr0911/ms-campuslab-notify/commit/9a9c689), [2232be6](https://github.com/Sicr0911/ms-campuslab-notify/commit/2232be6) |
| 19 | Declaración centralizada de Queue/Exchange/Binding (notificaciones, tickets, vouchers, DLQ) con nombres desde `application.yml` | ✅ | ms-campuslab-notify | `RabbitMqConfig` + `NotifyRabbitProperties` (`campuslab.rabbitmq.*`); `MsCampuslabNotifyApplicationTests` | EP3 [9a9c689](https://github.com/Sicr0911/ms-campuslab-notify/commit/9a9c689) |
| 20 | Idempotencia por `eventId` | 🟡 | ms-campuslab-notify | `ProcessedEventTracker` (en memoria: se pierde al reiniciar y no se comparte entre réplicas) | main [efe08d3](https://github.com/Sicr0911/ms-campuslab-notify/commit/efe08d3) |
| 21 | Envío real de email/push | ❌ | ms-campuslab-notify | Fuera de alcance: se simula con un log | — |
| 21b | Consumidores agrupados por dominio funcional (`notificacion`, `preparacion`, `documento`) con la configuración de mensajería separada (`config`) | ✅ | ms-campuslab-notify | Paquetes de dominio + `messaging/ConsumidorConAck`; tabla en el README de notify | EP3 [2232be6](https://github.com/Sicr0911/ms-campuslab-notify/commit/2232be6) |
| 21c | Nombres de exchanges y routing keys centralizados también en los productores, con beans de `Exchange` | ✅ | ms-campuslab-bookings, ms-campuslab-catalog | `RabbitMqProperties` + `RabbitMqConfig` (`campuslab.rabbitmq.*` en `application.yml`); sin nombres en el código de negocio | EP3 [3c39975](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/3c39975), [f049f35](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/f049f35) |
| 21e | Confirmación del broker (publisher confirms) y timeout de conexión de 5 s en los productores | ✅ | ms-campuslab-bookings, ms-campuslab-catalog | `publisher-confirm-type: correlated`, `connection-timeout: 5s`; `OutboxRelay`, `RabbitMqConfig` de catalog | EP3 |
| 21d | Mensajes no enrutables registrados en log del lado productor | ✅ | ms-campuslab-bookings, ms-campuslab-catalog | `spring.rabbitmq.template.mandatory=true` + `RabbitMqConfig#mensajesNoEnrutadosCustomizer` (`log.error` con exchange, routing key y cuerpo) | EP3 [3c39975](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/3c39975), [f049f35](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/f049f35) |
| **Administración de RabbitMQ** |||||
| 22 | Estado del broker y listado de colas | ✅ | ms-campuslab-rabbitmq-admin | `GET /api/admin/rabbitmq/overview`, `GET /api/admin/rabbitmq/queues` | main [dc1dd4a](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/dc1dd4a); EP3 [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587) |
| 23 | Capa de servicio con la lógica de crear/actualizar/eliminar | ✅ | ms-campuslab-rabbitmq-admin | `RabbitAdminService`; `RabbitAdminServiceTest` | EP3 [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587) |
| 24 | Administrar colas (crear, actualizar, eliminar) | ✅ | ms-campuslab-rabbitmq-admin | `POST /queues`, `PUT /queues/{name}`, `DELETE /queues/{name}?ifEmpty=` | EP3 [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587) |
| 25 | Administrar exchanges (listar, crear, actualizar, eliminar) | ✅ | ms-campuslab-rabbitmq-admin | `GET/POST /exchanges`, `PUT /exchanges/{name}`, `DELETE /exchanges/{name}?ifUnused=` | EP3 [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587) |
| 26 | Administrar bindings (listar, crear, eliminar) | ✅ | ms-campuslab-rabbitmq-admin | `GET/POST /bindings`, `DELETE /bindings?exchange=&queue=&routingKey=` | EP3 [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587) |
| 27 | Validación de entradas (`@NotBlank`, `@NotNull`, `@Pattern`, `@Valid`) | ✅ | ms-campuslab-rabbitmq-admin | `QueueRequestDTO`, `ExchangeRequestDTO`, `BindingRequestDTO`; 400 con detalle por campo; `RabbitMqAdminControllerTest` | EP3 [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587) |
| 28 | Protección de la topología productiva (no se modifica ni elimina) | ✅ | ms-campuslab-rabbitmq-admin | `campuslab.rabbitmq.protected-resources` → 409 | EP3 [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587) |
| 28b | API REST del administrador documentada (endpoints, ejemplos, validaciones y códigos de error) | ✅ | ms-campuslab-rabbitmq-admin | [`README.md`](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/blob/ep3/entrega/README.md) | EP3 [4fdb661](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/4fdb661) |
| 28c | Reprocesar los mensajes de una DLQ (devolverlos a su cola de origen) | ✅ | ms-campuslab-rabbitmq-admin, Front-CampusLab | `POST /api/admin/rabbitmq/queues/{dlq}/reprocesar`; botón **Reprocesar** en el panel; `RabbitAdminServiceTest` | EP3 |
| 29 | Panel de administración RabbitMQ en el frontend (overview, colas, exchanges, bindings) | ✅ | Front-CampusLab | Ruta `/admin/rabbitmq` (solo ADMIN): `pages/rabbitmq/`, `RabbitmqAdminService`; `rabbitmq.spec.ts` | EP3 [86f684d](https://github.com/TomasZamora10/Front-CampusLab/commit/86f684d) |
| 29b | Topología RabbitMQ versionada | ✅ | infra (repo BFF) | `infra/mq/definitions.json` (exchanges, colas, DLQ y bindings), igual a la que declara `RabbitMqConfig` de notify | EP3 [2db5135](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/2db5135) |
| **Auditoría y reportes (Kafka)** |||||
| 30 | Timeline de auditoría por reserva y búsqueda con filtros | ✅ | ms-campuslab-audit | `GET /api/audit/reservas/{reservaId}`, `GET /api/audit` | main [be6884e](https://github.com/Sicr0911/ms-campuslab-audit/commit/be6884e) |
| 30b | Panel del Auditor: resumen del periodo, eventos con detalle (quién aprobó, motivo), cancelaciones y exportación CSV | ✅ | ms-campuslab-audit, Front-CampusLab | `GET /api/audit/resumen`, `GET /api/audit?reservaId=`; `pages/audit/` | EP3 |
| 30c | Formulario de solicitud de información del Auditor, respondido por Admin en la misma web | ✅ | ms-campuslab-audit, Front-CampusLab | `POST/GET /api/audit/solicitudes`, `PUT /api/audit/solicitudes/{id}/respuesta` (solo ADMIN); tabla `SOLICITUDES_INFORMACION` (V2); `SolicitudInformacionControllerTest`, `audit.spec.ts` | EP3 |
| 31 | Consumo idempotente de `bookings.events` con DLT | ✅ | ms-campuslab-audit | `BookingsEventListener`, `KafkaConsumerConfig` (`bookings.events.audit-svc.DLT`); `MsCampuslabAuditApplicationTests` | main [be6884e](https://github.com/Sicr0911/ms-campuslab-audit/commit/be6884e); tests EP3 [beabe6b](https://github.com/Sicr0911/ms-campuslab-audit/commit/beabe6b) |
| 32 | KPIs y recursos más reservados por rango | ✅ | ms-campuslab-report | `GET /api/report/kpis?range=last24h`, `GET /api/report/top-resources?range=last7d`; `RangeParserTest` | main [465f734](https://github.com/Sicr0911/ms-campuslab-report/commit/465f734); tests EP3 [aed8ace](https://github.com/Sicr0911/ms-campuslab-report/commit/aed8ace) |
| 33 | Administración de Kafka (topics, consumer groups) | ✅ | ms-campuslab-kafka-admin | `GET /api/admin/kafka/topics`, `GET /api/admin/kafka/consumer-groups` | main [e5f35c9](https://github.com/Sicr0911/ms-campuslab-kafka-admin/commit/e5f35c9); tests EP3 [7ca2f64](https://github.com/Sicr0911/ms-campuslab-kafka-admin/commit/7ca2f64) |
| **Pruebas** |||||
| 34 | Prueba de carga de contexto (`@SpringBootTest`) | ✅ | todos los backend | `src/test/java/**/*ApplicationTests.java` en notify, rabbitmq-admin, report, audit, catalog, kafka-admin y bff (sin infraestructura externa: H2, mocks y listeners desactivados) | EP3 [9a9c689](https://github.com/Sicr0911/ms-campuslab-notify/commit/9a9c689), [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587), [aed8ace](https://github.com/Sicr0911/ms-campuslab-report/commit/aed8ace), [beabe6b](https://github.com/Sicr0911/ms-campuslab-audit/commit/beabe6b), [4b620ad](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/4b620ad), [7ca2f64](https://github.com/Sicr0911/ms-campuslab-kafka-admin/commit/7ca2f64), [2db5135](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/2db5135) |
| 35 | Pruebas unitarias de reglas de negocio | ✅ | bookings, rabbitmq-admin, notify, report, kafka-admin | `ReservaServiceImplTest`, `ReservaEventPublisherTest`, `RabbitAdminServiceTest`, `ConsumidorConAckTest`, `EmailNotificationListenerTest`, `VoucherGenerationListenerTest`, `RangeParserTest`, `KafkaAdminServiceTest` | main [af70394](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/af70394); EP3 [3c39975](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/3c39975), [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587), [2232be6](https://github.com/Sicr0911/ms-campuslab-notify/commit/2232be6), [aed8ace](https://github.com/Sicr0911/ms-campuslab-report/commit/aed8ace), [7ca2f64](https://github.com/Sicr0911/ms-campuslab-kafka-admin/commit/7ca2f64) |
| 36 | Pruebas de seguridad por rol (401/403), con el claim `roles` tal como lo emite Azure (`Admin`, `Tecnico`, `Estudiante`, `Auditor`) | ✅ | bff, audit, rabbitmq-admin, kafka-admin | `MatrizDeRolesTest` (4 roles × 16 rutas), `RolesDeAzureTest`, `CampuslabBffApplicationTests`, `RabbitMqAdminControllerTest`, `MsCampuslabKafkaAdminApplicationTests` | EP3 [2db5135](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/2db5135), [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587), [7ca2f64](https://github.com/Sicr0911/ms-campuslab-kafka-admin/commit/7ca2f64) |
| 37 | Pruebas del frontend (componentes con MSAL y HTTP simulados) | ✅ | Front-CampusLab | `npm test`: 16 tests en 10 specs; `src/testing/providers-de-prueba.ts` | EP3 [86f684d](https://github.com/TomasZamora10/Front-CampusLab/commit/86f684d) |
| **Kafka (EP5)** |||||
| 39 | Arquitectura Kafka con docker-compose: **ensemble Zookeeper de 3 nodos y 3 brokers** | ✅ | infra (repo BFF) | [`infra/kafka/docker-compose.yml`](../infra/kafka/docker-compose.yml): `zookeeper-1..3` (`ZOOKEEPER_SERVERS`, healthcheck `srvr` → leader/follower), `kafka-1..3` (`KAFKA_ZOOKEEPER_CONNECT` a los 3 nodos, replicación 3, `min.insync.replicas=2`); probado: 1 leader + 2 followers y, al detener al leader, se reelige otro y Kafka sigue produciendo y creando tópicos | EP5 [08a4b41](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/08a4b41) |
| 40 | Creación declarativa de tópicos (particiones, réplicas y configuración) | ✅ | infra (repo BFF), bookings, catalog, audit, report | [`create-topics.sh`](../infra/kafka/create-topics.sh) (contenedor `kafka-init`) y beans `NewTopic` en cada microservicio | EP5 [08a4b41](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/08a4b41) |
| 41 | Kafka-UI con docker-compose para administrar brokers, tópicos y consumer groups | ✅ | infra (repo BFF) | [`infra/kafka/docker-compose.ui.yml`](../infra/kafka/docker-compose.ui.yml) (`http://localhost:8090`, login) | EP5 [08a4b41](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/08a4b41) |
| 42 | Cluster RabbitMQ de 3 nodos con docker-compose y topología precargada | ✅ | infra (repo BFF) | [`infra/mq/docker-compose.yml`](../infra/mq/docker-compose.yml), [`rabbitmq.conf`](../infra/mq/rabbitmq.conf) (`classic_config`, `pause_minority`), `rabbitmq-init` carga [`definitions.json`](../infra/mq/definitions.json) | EP5 [08a4b41](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/08a4b41), [a5c355c](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/a5c355c) |
| 43 | Productor Kafka de reservas con DTO tipados, key = id de reserva y `acks=all` | ✅ | ms-campuslab-bookings | `ReservaKafkaEventPublisher`, `KafkaProducerConfig`, `KafkaEventDTO`; `ReservaKafkaProducerIntegrationTest` (broker embebido de 3 brokers) | EP5 [4e8b8d7](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/4e8b8d7), [a882f71](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/a882f71) |
| 44 | Productor Kafka del stock (`catalog.stock.events`, tópico compactado) | ✅ | ms-campuslab-catalog | `CatalogStockKafkaPublisher`, `KafkaProducerConfig`; `CatalogStockKafkaProducerIntegrationTest` | EP5 [29a0146](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/29a0146), [3d6a209](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/3d6a209) |
| 45 | Consumidores Kafka de auditoría (`bookings.events` y `catalog.stock.events`, grupo `audit-svc`) | ✅ | ms-campuslab-audit | `BookingsEventListener`, `CatalogStockEventListener`, `EventParser` (validación del contrato); tabla `AUDIT_STOCK_EVENTS` (V3); `KafkaFlujoCompletoIntegrationTest` | EP5 [a9c9a00](https://github.com/Sicr0911/ms-campuslab-audit/commit/a9c9a00), [9651a72](https://github.com/Sicr0911/ms-campuslab-audit/commit/9651a72) |
| 46 | Consumidor Kafka de KPIs (grupo `report-svc`) | ✅ | ms-campuslab-report | `BookingsEventListener`, `ReservaSnapshotService` (aplica solo eventos más nuevos); `KafkaFlujoCompletoIntegrationTest` | EP5 [2a6a280](https://github.com/Sicr0911/ms-campuslab-report/commit/2a6a280), [37be4fd](https://github.com/Sicr0911/ms-campuslab-report/commit/37be4fd) |
| 47 | Manejo de errores en consumidores Kafka: contrato inválido → DLT sin reintentos; otros errores → 3 reintentos con backoff (1 s, 2 s, 4 s) registrados en log → DLT | ✅ | ms-campuslab-audit, ms-campuslab-report | `KafkaConsumerConfig` (`DefaultErrorHandler` + `DeadLetterPublishingRecoverer`); `KafkaFlujoCompletoIntegrationTest` | EP5 [a9c9a00](https://github.com/Sicr0911/ms-campuslab-audit/commit/a9c9a00), [2a6a280](https://github.com/Sicr0911/ms-campuslab-report/commit/2a6a280) |
| 48 | Administrador Kafka: crear, consultar, **modificar configuraciones**, aumentar particiones y eliminar tópicos; consultar, resetear offsets y eliminar consumer groups | ✅ | ms-campuslab-kafka-admin | `GET/POST /topics`, `GET/DELETE /topics/{name}`, `PUT /topics/{name}/configs`, `PUT /topics/{name}/partitions`, `GET/DELETE /consumer-groups/{id}`, `POST /consumer-groups/{id}/reset-offsets`; tópicos internos `__*` protegidos; `KafkaAdminServiceIntegrationTest` (cluster embebido de 3 brokers) | EP5 [7332d4f](https://github.com/Sicr0911/ms-campuslab-kafka-admin/commit/7332d4f), [f4d7fe1](https://github.com/Sicr0911/ms-campuslab-kafka-admin/commit/f4d7fe1) |

## Pull Requests de la entrega

Todos los cambios de la EP3 están en la rama `ep3/entrega` de cada repositorio.

| Repositorio | Commits EP3 | Rama | Pull Request |
|---|---|---|---|
| MS-Campuslab-Bookings | [3c39975](https://github.com/Sicr0911/MS-Campuslab-Bookings/commit/3c39975) | [ep3/entrega](https://github.com/Sicr0911/MS-Campuslab-Bookings/tree/ep3/entrega) | [#1](https://github.com/Sicr0911/MS-Campuslab-Bookings/pull/1) |
| ms-campuslab-notify | [9a9c689](https://github.com/Sicr0911/ms-campuslab-notify/commit/9a9c689), [2232be6](https://github.com/Sicr0911/ms-campuslab-notify/commit/2232be6) | [ep3/entrega](https://github.com/Sicr0911/ms-campuslab-notify/tree/ep3/entrega) | [#1](https://github.com/Sicr0911/ms-campuslab-notify/pull/1) |
| ms-campuslab-rabbitmq-admin | [5179587](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/5179587), [4fdb661](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/commit/4fdb661) | [ep3/entrega](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/tree/ep3/entrega) | [#1](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/pull/1) |
| ms-campuslab-report | [aed8ace](https://github.com/Sicr0911/ms-campuslab-report/commit/aed8ace) | [ep3/entrega](https://github.com/Sicr0911/ms-campuslab-report/tree/ep3/entrega) | [#1](https://github.com/Sicr0911/ms-campuslab-report/pull/1) |
| ms-campuslab-audit | [beabe6b](https://github.com/Sicr0911/ms-campuslab-audit/commit/beabe6b) | [ep3/entrega](https://github.com/Sicr0911/ms-campuslab-audit/tree/ep3/entrega) | [#1](https://github.com/Sicr0911/ms-campuslab-audit/pull/1) |
| ms-campuslab-catalog | [4b620ad](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/4b620ad), [f049f35](https://github.com/TomasZamora10/ms-campuslab-catalog/commit/f049f35) | [ep3/entrega](https://github.com/TomasZamora10/ms-campuslab-catalog/tree/ep3/entrega) | [#1](https://github.com/TomasZamora10/ms-campuslab-catalog/pull/1) |
| ms-campuslab-kafka-admin | [7ca2f64](https://github.com/Sicr0911/ms-campuslab-kafka-admin/commit/7ca2f64) | [ep3/entrega](https://github.com/Sicr0911/ms-campuslab-kafka-admin/tree/ep3/entrega) | [#1](https://github.com/Sicr0911/ms-campuslab-kafka-admin/pull/1) |
| MS-Campuslab-BFF | [2db5135](https://github.com/Sicr0911/MS-Campuslab-BFF/commit/2db5135) | [ep3/entrega](https://github.com/Sicr0911/MS-Campuslab-BFF/tree/ep3/entrega) | [#1](https://github.com/Sicr0911/MS-Campuslab-BFF/pull/1) |
| Front-CampusLab | [86f684d](https://github.com/TomasZamora10/Front-CampusLab/commit/86f684d) | [ep3/entrega](https://github.com/TomasZamora10/Front-CampusLab/tree/ep3/entrega) | [#1](https://github.com/TomasZamora10/Front-CampusLab/pull/1) |

Los cambios de la EP5 y de la entrega final (EFT) van en estos Pull Requests hacia `main`:

| Repositorio | Rama | Pull Request |
|---|---|---|
| MS-Campuslab-BFF (infra Kafka, RabbitMQ y Kafka-UI) | [ep5/entrega](https://github.com/Sicr0911/MS-Campuslab-BFF/tree/ep5/entrega) | [#2](https://github.com/Sicr0911/MS-Campuslab-BFF/pull/2) |
| MS-Campuslab-Bookings | [ep5/entrega](https://github.com/Sicr0911/MS-Campuslab-Bookings/tree/ep5/entrega) | [#2](https://github.com/Sicr0911/MS-Campuslab-Bookings/pull/2) |
| ms-campuslab-catalog | [ep5/entrega](https://github.com/TomasZamora10/ms-campuslab-catalog/tree/ep5/entrega) | [#2](https://github.com/TomasZamora10/ms-campuslab-catalog/pull/2) |
| ms-campuslab-audit | [ep5/entrega](https://github.com/Sicr0911/ms-campuslab-audit/tree/ep5/entrega) | [#2](https://github.com/Sicr0911/ms-campuslab-audit/pull/2) |
| ms-campuslab-report | [ep5/entrega](https://github.com/Sicr0911/ms-campuslab-report/tree/ep5/entrega) | [#2](https://github.com/Sicr0911/ms-campuslab-report/pull/2) |
| ms-campuslab-kafka-admin | [ep5/entrega](https://github.com/Sicr0911/ms-campuslab-kafka-admin/tree/ep5/entrega) | [#2](https://github.com/Sicr0911/ms-campuslab-kafka-admin/pull/2) |
| ms-campuslab-notify | [ep5/entrega](https://github.com/Sicr0911/ms-campuslab-notify/tree/ep5/entrega) | [#2](https://github.com/Sicr0911/ms-campuslab-notify/pull/2) |
| ms-campuslab-rabbitmq-admin | [ep3/entrega](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/tree/ep3/entrega) | [#2](https://github.com/Sicr0911/ms-campuslab-rabbitmq-admin/pull/2) |
| Front-CampusLab | [ep3/entrega](https://github.com/TomasZamora10/Front-CampusLab/tree/ep3/entrega) | [#2](https://github.com/TomasZamora10/Front-CampusLab/pull/2) |

## Cómo verificar

```bash
# En cada microservicio backend
mvn test

# En el frontend
npm test
```

Ningún test necesita RabbitMQ, Kafka, Oracle ni el IdP: catalog, report y
audit usan el perfil `test` (H2 en memoria), notify desactiva el arranque de
sus listeners y el BFF, rabbitmq-admin y kafka-admin simulan el token con
`jwt()` de spring-security-test.

## Despliegue

| # | Funcionalidad | Estado | Componente | Evidencia verificable | Commit / PR |
|---|---|---|---|---|---|
| 38 | Despliegue reproducible en `ec2-apps` con Docker Compose; solo Caddy (HTTPS 443/80) expuesto a internet | ✅ | infra (repo BFF) | [`infra/aws/docker-compose.yml`](../infra/aws/docker-compose.yml), [`Caddyfile`](../infra/aws/Caddyfile), [`.env.example`](../infra/aws/.env.example), [`infra/aws/README.md`](../infra/aws/README.md) | EP3 |
