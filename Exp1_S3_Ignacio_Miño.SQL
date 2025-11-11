SET SQLBLANKLINES ON
SET PAGESIZE 300
SET LINESIZE 220
SET TRIMSPOOL ON
SET TAB OFF
SET VERIFY OFF
SET FEEDBACK ON

DEFINE RENTA_MINIMA = 190000;
DEFINE RENTA_MAXIMA = 1200000;
UNDEFINE SUELDO_PROMEDIO_MINIMO
DEFINE SUELDO_PROMEDIO_MINIMO = 400000;

PROMPT
PROMPT ==========================================================
PROMPT ===============  CASO 1: CLIENTES (S1–S2)  ===============
PROMPT ==========================================================

CLEAR COLUMNS
COLUMN "RUT Cliente"             FORMAT A16
COLUMN "Nombre Completo Cliente" FORMAT A40
COLUMN "Dirección Cliente"       FORMAT A80
COLUMN "Renta Cliente"           FORMAT A15
COLUMN "Celular Cliente"         FORMAT A14
COLUMN "Tramo Renta Cliente"     FORMAT A10

SELECT
  REGEXP_REPLACE(TO_CHAR(numrut_cli),'(\d)(?=(\d{3})+(?!\d))','\1.') || '-' || dvrut_cli  AS "RUT Cliente",
  INITCAP(TRIM(nombre_cli || ' ' || appaterno_cli || ' ' || apmaterno_cli))               AS "Nombre Completo Cliente",
  REGEXP_REPLACE(
    REGEXP_REPLACE(
      REPLACE(REPLACE(direccion_cli, 'Nº', 'N°'), 'N�', 'N°'),
      'N°\s*([0-9A-Z]+)', 'N° \1', 1, 0, 'i'
    ),
    '\s{2,}', ' '
  )                                                                                        AS "Dirección Cliente",
  TO_CHAR(renta_cli,'$999G999G990')                                                        AS "Renta Cliente",
  celular_cli                                                                              AS "Celular Cliente",
  CASE
    WHEN renta_cli > 500000                  THEN 'TRAMO 1'
    WHEN renta_cli BETWEEN 400000 AND 500000 THEN 'TRAMO 2'
    WHEN renta_cli BETWEEN 200000 AND 399999 THEN 'TRAMO 3'
    ELSE 'TRAMO 4'
  END                                                                                      AS "Tramo Renta Cliente"
FROM cliente
WHERE celular_cli IS NOT NULL
  AND renta_cli BETWEEN &RENTA_MINIMA AND &RENTA_MAXIMA
ORDER BY "Nombre Completo Cliente";

PROMPT
PROMPT ==========================================================
PROMPT ===========  CASO 2: SUELDO PROM. por GRUPO (S3) =========
PROMPT ==========================================================

CLEAR COLUMNS
COLUMN "CODIGO_CATEGORIA"      FORMAT 90
COLUMN "DESCRIPCION_CATEGORIA" FORMAT A25
COLUMN "CANTIDAD_EMPLEADOS"    FORMAT 9999
COLUMN "SUCURSAL"              FORMAT A32
COLUMN "SUELDO_PROMEDIO"       FORMAT A15

SELECT
  c.id_categoria_emp                                                           AS "CODIGO_CATEGORIA",
  NVL(c.desc_categoria_emp,'Sin categoría')                                    AS "DESCRIPCION_CATEGORIA",
  COUNT(e.numrut_emp)                                                          AS "CANTIDAD_EMPLEADOS",
  'Sucursal ' ||
  REGEXP_REPLACE(
    REPLACE(s.desc_sucursal,'Susursal','Sucursal'),
    '^\s*(Sucursal)\s*', '', 1, 1, 'i'
  )                                                                            AS "SUCURSAL",
  TO_CHAR(
    ROUND(AVG(NVL(hab.sueldo_hab, e.sueldo_emp))),
    '$9G999G999'
  )                                                                            AS "SUELDO_PROMEDIO"
FROM empleado e
JOIN categoria_empleado c ON c.id_categoria_emp = e.id_categoria_emp
JOIN sucursal s           ON s.id_sucursal     = e.id_sucursal
LEFT JOIN (
  SELECT numrut_emp,
         AVG(NVL(sueldo_base,0) + NVL(comision_arriendo,0)) AS sueldo_hab
  FROM haberes
  GROUP BY numrut_emp
) hab ON hab.numrut_emp = e.numrut_emp
GROUP BY
  c.id_categoria_emp,
  NVL(c.desc_categoria_emp,'Sin categoría'),
  s.id_sucursal, s.desc_sucursal
HAVING AVG(NVL(hab.sueldo_hab, e.sueldo_emp)) > &SUELDO_PROMEDIO_MINIMO
ORDER BY AVG(NVL(hab.sueldo_hab, e.sueldo_emp)) DESC;

PROMPT
PROMPT ---- Top 10 por sueldo promedio (sin HAVING) ----

SELECT
  c.id_categoria_emp                                                           AS "CODIGO_CATEGORIA",
  NVL(c.desc_categoria_emp,'Sin categoría')                                    AS "DESCRIPCION_CATEGORIA",
  COUNT(e.numrut_emp)                                                          AS "CANTIDAD_EMPLEADOS",
  'Sucursal ' ||
  REGEXP_REPLACE(
    REPLACE(s.desc_sucursal,'Susursal','Sucursal'),
    '^\s*(Sucursal)\s*', '', 1, 1, 'i'
  )                                                                            AS "SUCURSAL",
  TO_CHAR(
    ROUND(AVG(NVL(hab.sueldo_hab, e.sueldo_emp))),
    '$9G999G999'
  )                                                                            AS "SUELDO_PROMEDIO"
FROM empleado e
JOIN categoria_empleado c ON c.id_categoria_emp = e.id_categoria_emp
JOIN sucursal s           ON s.id_sucursal     = e.id_sucursal
LEFT JOIN (
  SELECT numrut_emp,
         AVG(NVL(sueldo_base,0) + NVL(comision_arriendo,0)) AS sueldo_hab
  FROM haberes
  GROUP BY numrut_emp
) hab ON hab.numrut_emp = e.numrut_emp
GROUP BY
  c.id_categoria_emp,
  NVL(c.desc_categoria_emp,'Sin categoría'),
  s.id_sucursal, s.desc_sucursal
ORDER BY AVG(NVL(hab.sueldo_hab, e.sueldo_emp)) DESC
FETCH FIRST 10 ROWS ONLY;

PROMPT
PROMPT ==========================================================
PROMPT =======  CASO 3: PROPIEDADES (PROMEDIOS y m2) (S3)  ======
PROMPT ==========================================================

CLEAR COLUMNS
COLUMN "TIPO_PROPIEDAD"        FORMAT A26
COLUMN "TOTAL_PROPIEDADES"     FORMAT 9999
COLUMN "ARRIENDO_PROMEDIO"     FORMAT 99999999
COLUMN "SUPERFICIE_PROMEDIO"   FORMAT 999999
COLUMN "ARRIENDO_x_m2"         FORMAT 999999
COLUMN "CLASIFICACIÓN"         FORMAT A12

SELECT
  NVL(tp.desc_tipo_propiedad,
      CASE p.id_tipo_propiedad
        WHEN 'A' THEN 'CASA'
        WHEN 'B' THEN 'DEPARTAMENTO'
        WHEN 'C' THEN 'LOCAL'
        WHEN 'D' THEN 'PARCELA SIN CASA'
        WHEN 'E' THEN 'PARCELA CON CASA'
        ELSE 'NO DEFINIDO'
      END)                                                             AS "TIPO_PROPIEDAD",
  COUNT(*)                                                             AS "TOTAL_PROPIEDADES",
  ROUND(AVG(NVL(p.valor_arriendo,0)))                                  AS "ARRIENDO_PROMEDIO",
  ROUND(AVG(NULLIF(p.superficie,0)))                                   AS "SUPERFICIE_PROMEDIO",
  ROUND( AVG(NVL(p.valor_arriendo,0)) / NULLIF(AVG(NULLIF(p.superficie,0)),0) )
                                                                       AS "ARRIENDO_x_m2",
  CASE 
    WHEN AVG(NVL(p.valor_arriendo,0)) / NULLIF(AVG(NULLIF(p.superficie,0)),0) < 5000
      THEN 'Económico'
    WHEN AVG(NVL(p.valor_arriendo,0)) / NULLIF(AVG(NULLIF(p.superficie,0)),0) <= 10000
      THEN 'Medio'
    ELSE 'Alto'
  END                                                                  AS "CLASIFICACIÓN"
FROM propiedad p
LEFT JOIN tipo_propiedad tp ON tp.id_tipo_propiedad = p.id_tipo_propiedad
GROUP BY
  NVL(tp.desc_tipo_propiedad,
      CASE p.id_tipo_propiedad
        WHEN 'A' THEN 'CASA'
        WHEN 'B' THEN 'DEPARTAMENTO'
        WHEN 'C' THEN 'LOCAL'
        WHEN 'D' THEN 'PARCELA SIN CASA'
        WHEN 'E' THEN 'PARCELA CON CASA'
        ELSE 'NO DEFINIDO'
      END)
HAVING ROUND( AVG(NVL(p.valor_arriendo,0)) / NULLIF(AVG(NULLIF(p.superficie,0)),0) ) > 1000
ORDER BY "ARRIENDO_x_m2" DESC;
