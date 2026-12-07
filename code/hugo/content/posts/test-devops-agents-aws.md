+++
title = 'Test de funcionamiento de AWS DevOps Agent'
date = 2026-12-07T10:05:00+01:00
draft = false
+++

Esta es una entrada de prueba creada para verificar el funcionamiento de **AWS DevOps Agent**, ya configurado en el entorno de AWS del proyecto.

## Objetivo de la prueba

Validar de extremo a extremo el flujo operativo tras añadir nuevo contenido al sitio estático generado con Hugo:

* **Detección de cambios y despliegue**: Comprobar que la actualización del repositorio dispara correctamente el flujo de integración y entrega continua.
* **Construcción de Hugo**: Verificar que la nueva entrada se compila sin errores y queda publicada en el sitio.
* **Observabilidad y respuesta**: Confirmar que AWS DevOps Agent monitoriza el estado del servicio, las métricas y los posibles eventos o incidencias asociados al despliegue.

## Qué se está comprobando

1. Generación correcta de la entrada en `code/hugo/content/posts/`.
2. Renderizado del contenido con la plantilla activa (`friend-ng`).
3. Trazabilidad y diagnóstico automático por parte de AWS DevOps Agent ante cualquier anomalía en la infraestructura o en el pipeline.

---

*Entrada generada como prueba de validación para AWS DevOps Agent.*
