DECLARE
  TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
  TYPE t_txt IS TABLE OF VARCHAR2(40) INDEX BY PLS_INTEGER;
  ahora     TIMESTAMP := SYS_EXTRACT_UTC(SYSTIMESTAMP);
  recursos  t_ids;
  n         PLS_INTEGER := 0;
  rid       NUMBER;
  usr       NUMBER;
  creada    TIMESTAMP;
  inicio    TIMESTAMP;
  evt_ts    TIMESTAMP;
  final_est VARCHAR2(20);
  reserva_id NUMBER;
  tipos     t_txt;
  estados   t_txt;
  k         PLS_INTEGER;
  aprobado  BOOLEAN;
  aprob_n   NUMBER;
  v_eid     VARCHAR2(36);
  v_tid     VARCHAR2(36);

  PROCEDURE recurso(p_nombre VARCHAR2, p_tipo VARCHAR2, p_desc VARCHAR2, p_ubic VARCHAR2, p_stock NUMBER) IS
    v_id NUMBER;
  BEGIN
    INSERT INTO CATALOG_RESOURCES (ID, NAME, RESOURCE_TYPE, DESCRIPTION, LOCATION, STOCK_CUPO, CREATED_AT, UPDATED_AT)
    VALUES (SEQ_CATALOG_RESOURCE.NEXTVAL, p_nombre, p_tipo, p_desc, p_ubic, p_stock, ahora - INTERVAL '45' DAY, ahora - INTERVAL '45' DAY)
    RETURNING ID INTO v_id;
    IF p_tipo <> 'INSUMO' THEN
      n := n + 1;
      recursos(n) := v_id;
    END IF;
  END;

  FUNCTION uuid RETURN VARCHAR2 IS
    g VARCHAR2(32) := LOWER(RAWTOHEX(SYS_GUID()));
  BEGIN
    RETURN SUBSTR(g,1,8)||'-'||SUBSTR(g,9,4)||'-'||SUBSTR(g,13,4)||'-'||SUBSTR(g,17,4)||'-'||SUBSTR(g,21,12);
  END;
BEGIN
  -- ---------- Catalogo ----------
  recurso('Laboratorio de Redes', 'LABORATORIO', 'Laboratorio con racks Cisco y estaciones de trabajo', 'Edificio A - Sala 101', 30);
  recurso('Laboratorio de Electronica', 'LABORATORIO', 'Mesones con fuentes de poder y protoboards', 'Edificio A - Sala 204', 24);
  recurso('Laboratorio de Quimica', 'LABORATORIO', 'Campanas de extraccion y material volumetrico', 'Edificio C - Sala 012', 20);
  recurso('Laboratorio de Computacion', 'LABORATORIO', '40 equipos con IDEs y Docker instalados', 'Edificio B - Sala 305', 40);
  recurso('Osciloscopio Rigol DS1054Z', 'EQUIPO', 'Osciloscopio digital 4 canales 50 MHz', 'Bodega Electronica', 8);
  recurso('Multimetro Fluke 117', 'EQUIPO', 'Multimetro digital True RMS', 'Bodega Electronica', 15);
  recurso('Impresora 3D Prusa MK4', 'EQUIPO', 'Impresora FDM, volumen 25x21x22 cm', 'Laboratorio de Prototipos', 3);
  recurso('Kit Arduino Uno', 'EQUIPO', 'Placa Arduino Uno con sensores basicos', 'Bodega Electronica', 25);
  recurso('Raspberry Pi 5', 'EQUIPO', 'Raspberry Pi 5 8GB con fuente y microSD', 'Bodega Electronica', 12);
  recurso('Proyector Epson', 'EQUIPO', 'Proyector portatil HDMI 3500 lumenes', 'Bodega Audiovisual', 0);
  recurso('Cable UTP Cat6 (metro)', 'INSUMO', 'Rollo de cable de red Cat6', 'Bodega Redes', 300);
  recurso('Filamento PLA 1kg', 'INSUMO', 'Filamento PLA 1.75 mm, colores varios', 'Laboratorio de Prototipos', 18);
  recurso('Guantes de nitrilo (caja)', 'INSUMO', 'Caja de 100 guantes talla M', 'Bodega Quimica', 40);
  recurso('Resistencias surtidas (kit)', 'INSUMO', 'Kit de 600 resistencias 1/4 W', 'Bodega Electronica', 0);

  -- ---------- Reservas + auditoria + snapshots de reportes ----------
  tipos(1) := 'RESERVA_CREADA';         estados(1) := 'SOLICITADA';
  tipos(2) := 'RESERVA_APROBADA';       estados(2) := 'APROBADA';
  tipos(3) := 'RESERVA_EN_PREPARACION'; estados(3) := 'EN_PREPARACION';
  tipos(4) := 'RESERVA_EN_USO';         estados(4) := 'EN_USO';
  tipos(5) := 'RESERVA_DEVUELTA';       estados(5) := 'DEVUELTA';

  FOR i IN 1..30 LOOP
    rid := recursos(MOD(i * 7, n) + 1);
    usr := 1000 + MOD(i, 6) + 1;
    -- Las 6 primeras caen en las ultimas 24 h (KPIs "last24h"); el resto en 30 dias.
    IF i <= 6 THEN
      creada := ahora - NUMTODSINTERVAL(i * 3 + 1, 'HOUR');
    ELSE
      creada := ahora - NUMTODSINTERVAL(MOD(i * 37, 28) + 1, 'DAY') - NUMTODSINTERVAL(MOD(i * 5, 9), 'HOUR');
    END IF;
    inicio := TRUNC(creada + INTERVAL '1' DAY) + NUMTODSINTERVAL(9 + MOD(i, 8), 'HOUR');

    -- Estado final: mas reservas cerradas en el pasado, mas abiertas en lo reciente.
    CASE MOD(i, 7)
      WHEN 0 THEN final_est := 'SOLICITADA';
      WHEN 1 THEN final_est := 'APROBADA';
      WHEN 2 THEN final_est := 'EN_PREPARACION';
      WHEN 3 THEN final_est := 'EN_USO';
      WHEN 6 THEN final_est := 'CANCELADA';
      ELSE        final_est := 'DEVUELTA';
    END CASE;
    aprobado := final_est NOT IN ('SOLICITADA', 'CANCELADA') OR (final_est = 'CANCELADA' AND MOD(i, 2) = 0);
    aprob_n := CASE WHEN aprobado THEN 1 ELSE 0 END;

    INSERT INTO RESERVAS (ID, RECURSO_ID, USUARIO_SOLICITANTE_ID, ESTADO, FECHA_INICIO, FECHA_FIN, OBSERVACIONES,
                          APROBADO_POR, FECHA_APROBACION, MOTIVO_CANCELACION, FECHA_CREACION, FECHA_ACTUALIZACION)
    VALUES (RESERVAS_SEQ.NEXTVAL, rid, usr, final_est, inicio, inicio + INTERVAL '2' HOUR,
            'Practica de laboratorio - seccion ' || TO_CHAR(100 + MOD(i, 5)),
            CASE WHEN aprob_n = 1 THEN 1 END,
            CASE WHEN aprob_n = 1 THEN creada + INTERVAL '20' MINUTE END,
            CASE WHEN final_est = 'CANCELADA' THEN 'Cambio de horario de la asignatura' END,
            creada, creada)
    RETURNING ID INTO reserva_id;

    -- Linea de tiempo de eventos hasta el estado final.
    k := 0;
    LOOP
      k := k + 1;
      EXIT WHEN k > 5;
      EXIT WHEN final_est = 'CANCELADA' AND ((aprobado AND k > 2) OR (NOT aprobado AND k > 1));
      evt_ts := creada + NUMTODSINTERVAL((k - 1) * 20, 'MINUTE');
      v_eid := uuid; v_tid := uuid;
      INSERT INTO AUDIT_ENTRIES (ID, EVENT_ID, EVENT_TYPE, RESERVA_ID, RECURSO_ID, USUARIO_ID, ESTADO, TRACE_ID,
                                 CORRELATION_ID, PAYLOAD_JSON, EVENT_TIMESTAMP, RECIBIDO_EN)
      VALUES (AUDIT_ENTRIES_SEQ.NEXTVAL, v_eid, tipos(k), reserva_id, rid, usr, estados(k), v_tid, 'reserva-' || reserva_id,
              '{"reservaId":' || reserva_id || ',"recursoId":' || rid || ',"usuarioId":' || usr || ',"estado":"' || estados(k) || '"}',
              evt_ts, evt_ts + INTERVAL '1' SECOND);
      EXIT WHEN estados(k) = final_est;
    END LOOP;

    IF final_est = 'CANCELADA' THEN
      evt_ts := creada + NUMTODSINTERVAL(k * 20, 'MINUTE');
      v_eid := uuid; v_tid := uuid;
      INSERT INTO AUDIT_ENTRIES (ID, EVENT_ID, EVENT_TYPE, RESERVA_ID, RECURSO_ID, USUARIO_ID, ESTADO, TRACE_ID,
                                 CORRELATION_ID, PAYLOAD_JSON, EVENT_TIMESTAMP, RECIBIDO_EN)
      VALUES (AUDIT_ENTRIES_SEQ.NEXTVAL, v_eid, 'RESERVA_CANCELADA', reserva_id, rid, usr, 'CANCELADA', v_tid, 'reserva-' || reserva_id,
              '{"reservaId":' || reserva_id || ',"recursoId":' || rid || ',"usuarioId":' || usr || ',"estado":"CANCELADA","motivo":"Cambio de horario de la asignatura"}',
              evt_ts, evt_ts + INTERVAL '1' SECOND);
    END IF;

    UPDATE RESERVAS SET FECHA_ACTUALIZACION = evt_ts WHERE ID = reserva_id;

    INSERT INTO REPORT_RESERVA_SNAPSHOTS (RESERVA_ID, RECURSO_ID, USUARIO_ID, ESTADO_ACTUAL, ULTIMO_EVENT_TYPE, FECHA_CREACION, ULTIMO_EVENTO_EN)
    VALUES (reserva_id, rid, usr, final_est,
            CASE final_est WHEN 'SOLICITADA' THEN 'RESERVA_CREADA' ELSE 'RESERVA_' || final_est END,
            creada, evt_ts);
  END LOOP;

  -- ---------- Solicitudes de informacion del Auditor ----------
  INSERT INTO SOLICITUDES_INFORMACION (ID, SOLICITANTE_SUB, SOLICITANTE_NOMBRE, CATEGORIA, ASUNTO, DESCRIPCION, RESERVA_ID,
                                       PERIODO_DESDE, PERIODO_HASTA, ESTADO, RESPUESTA, RESPONDIDA_POR, CREADA_EN, RESPONDIDA_EN)
  VALUES (SOLICITUDES_INFO_SEQ.NEXTVAL, 'seed-auditor', 'Auditor de ejemplo', 'CANCELACIONES', 'Motivo de cancelaciones del mes',
          'Se requiere detalle de las reservas canceladas durante el ultimo mes y quien las aprobo.', NULL,
          ahora - INTERVAL '30' DAY, ahora, 'PENDIENTE', NULL, NULL, ahora - INTERVAL '2' DAY, NULL);
  INSERT INTO SOLICITUDES_INFORMACION (ID, SOLICITANTE_SUB, SOLICITANTE_NOMBRE, CATEGORIA, ASUNTO, DESCRIPCION, RESERVA_ID,
                                       PERIODO_DESDE, PERIODO_HASTA, ESTADO, RESPUESTA, RESPONDIDA_POR, CREADA_EN, RESPONDIDA_EN)
  VALUES (SOLICITUDES_INFO_SEQ.NEXTVAL, 'seed-auditor', 'Auditor de ejemplo', 'INVENTARIO', 'Stock agotado de proyectores',
          'El proyector Epson figura con stock 0, se solicita confirmar si hay reposicion programada.', NULL,
          NULL, NULL, 'RESPONDIDA', 'Se solicito reposicion de 4 unidades, llegan la proxima semana.', 'Administrador CampusLab',
          ahora - INTERVAL '6' DAY, ahora - INTERVAL '5' DAY);

  COMMIT;
END;
/
