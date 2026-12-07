# Seguridad Zero Trust, Identidad IAM y Cumplimiento

La infraestructura en `iac/` aplica controles defensivos en profundidad alineados con las Skills `zero-trust-least-privilege` y `network-elements-hardening`, eliminando credenciales estáticas siempre que es posible y acotando permisos a nivel de ARN exacto.

---

## 1. Integración Segura con GitHub (Cero Secretos Estáticos)

El módulo `iac/modules/web/main.tf` soporta tres mecanismos jerárquicos para conectar el repositorio `https://github.com/JaYelamos/jayelamosweb` con AWS Amplify, gobernados por el bloque `check "github_token_single_source"` en `iac/main.tf` (que alerta si se configuran simultáneamente `github_access_token` y `github_token_secret_arn`):

1. **Opción Recomendada — AWS Amplify GitHub App ($0/mes, Zero Trust)**:
   - `github_access_token = null` y `github_token_secret_arn = null`.
   - La autorización se delega en la GitHub App oficial de Amplify mediante tokens efímeros gestionados por AWS, sin almacenar PATs en variables ni en el estado de OpenTofu.
2. **Opción Gestionada — AWS Secrets Manager (`github_token_secret_arn`)**:
   - OpenTofu lee dinámicamente el secreto en tiempo de despliegue (`data.aws_secretsmanager_secret_version.github_token`) sin otorgar permisos de Secrets Manager al rol de ejecución `amplify_service`.
   - *Nota técnica (`hashicorp/aws 5.81.0`)*: `aws_amplify_app.access_token` aún no es un atributo *write-only* en el proveedor, por lo que no puede recibir un recurso `ephemeral "aws_secretsmanager_secret_version"`. Por ello, si se utiliza `github_token_secret_arn` o `github_access_token`, se debe activar el cifrado nativo de estado (`iac/encryption.tf.example`) o un backend remoto S3 cifrado con KMS (`iac/backend.tf.example`).
3. **Opción Transitoria — Variable Sensible (`TF_VAR_github_access_token`)**:
   - Variable marcada como `sensitive = true`, nunca escrita en archivos versionados (`.gitignore` bloquea `*.tfvars` y `.env*`).

---

## 2. Identidad y Mínimo Privilegio (IAM)

### 2.1 Rol de Servicio de AWS Amplify (`iac/modules/web/identity.tf`)
- **Recurso**: `aws_iam_role.amplify_service` (`${var.app_name}-amplify-service-role`).
- **Política de Confianza (`AssumeRole`)**:
  - Principal exclusivo: `Service = "amplify.amazonaws.com"`.
  - Protección **Confused Deputy**: condición `StringEquals` sobre `aws:SourceAccount = data.aws_caller_identity.current.account_id`. *(Nota de diseño: se usa `aws:SourceAccount` en lugar de `aws:SourceArn` para evitar dependencia circular durante la creación de `aws_amplify_app`).*
- **Política Inline (`aws_iam_role_policy.amplify_least_privilege`)**:
  - **Transporte cifrado obligatorio**: Todas las sentencias exigen `Bool: { "aws:SecureTransport" = "true" }`.
  - **Creación acotada de grupo de logs**: `logs:CreateLogGroup` restringido exactamente al ARN `aws_cloudwatch_log_group.amplify.arn` (sin comodín `*`).
  - **Escritura acotada de eventos**: `logs:CreateLogStream`, `logs:PutLogEvents` y `logs:DescribeLogStreams` restringidos estrictamente al ARN de `aws_cloudwatch_log_group.amplify` y sus streams (`:*`).
  - **Sin permisos innecesarios de Secrets Manager**: El rol de servicio de Amplify nunca lee Secrets Manager en tiempo de ejecución (la lectura puntual de despliegue, en caso de usarse, recae en la identidad de despliegue de OpenTofu).

### 2.2 Federación OIDC Opcional para GitHub Actions (`iac/main.tf`)
Activada bajo demanda con `enable_github_oidc = true`:
- **Proveedor OIDC**: `https://token.actions.githubusercontent.com` con audiencia `sts.amazonaws.com`.
- **Rol IAM (`aws_iam_role.github_actions_ci`)**:
  - Condición `StringEquals` estricta sobre `token.actions.githubusercontent.com:aud = ["sts.amazonaws.com"]`.
  - Condición `StringEquals` estricta sobre `token.actions.githubusercontent.com:sub = ["repo:JaYelamos/jayelamosweb:ref:refs/heads/main"]` (derivada dinámicamente desde `var.repository_url` y `var.branch_name`, impidiendo que forks o ramas no autorizadas asuman el rol).
- **Permisos acotados (`aws_iam_role_policy.github_actions_amplify`)**:
  - Solo permite `amplify:GetApp`, `amplify:GetBranch`, `amplify:GetJob`, `amplify:ListJobs` y `amplify:StartJob`.
  - Recursos limitados al ARN de la aplicación Amplify, la rama `var.branch_name` y sus `jobs/*`, con condición `aws:SecureTransport = "true"`.

---

## 3. Endurecimiento de Cabeceras HTTP (`custom_headers`)

AWS Amplify inyecta en todas las rutas (`pattern: '**/*'`) las siguientes cabeceras de defensa en navegador:

| Cabecera HTTP | Valor Configurado | Objetivo de Seguridad |
| :--- | :--- | :--- |
| `Strict-Transport-Security` | `max-age=31536000; includeSubDomains; preload` | Fuerza HTTPS durante 1 año en dominio raíz y subdominios. |
| `Content-Security-Policy` | `default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; font-src 'self' data:; connect-src 'self'; object-src 'none'; base-uri 'self'; form-action 'none'; frame-ancestors 'none'; upgrade-insecure-requests` | Bloquea scripts inline (`script-src 'self'` sin `'unsafe-inline'`), envío de formularios (`form-action 'none'`), objetos embebidos, clickjacking y contenido mixto manteniendo estilos inline propios del tema `friend-ng`. |
| `X-Content-Type-Options` | `nosniff` | Impide MIME-sniffing en navegadores. |
| `X-Frame-Options` | `DENY` | Bloquea embebido en `<iframe>` (defensa adicional a `frame-ancestors 'none'`). |
| `Referrer-Policy` | `strict-origin-when-cross-origin` | Evita fuga de rutas completas hacia orígenes externos. |
| `Permissions-Policy` | `camera=(), microphone=(), geolocation=(), payment=()` | Deshabilita APIs sensibles del navegador innecesarias en un blog. |

### 3.1 Excepción Arquitectónica / FinOps sobre AWS WAF (`R-ELM-04` / `R-OPT-02`)
- **Decisión**: No se aprovisiona una distribución CloudFront propia con `aws_wafv2_web_acl` delante de AWS Amplify Hosting.
- **Justificación técnica y económica**:
  1. El sitio desplegado es **100% estático e inmutable** (HTML/CSS/JS precompilados por Hugo sin backend dinámico, APIs, autenticación de usuarios, base de datos ni formularios).
  2. La CDN gestionada de AWS Amplify incluye protección DDoS L3/L4 mediante **AWS Shield Standard** a **$0/mes**, complementada con TLS gestionado (`AMPLIFY_MANAGED`) y cabeceras HTTP estrictas en L7 (`CSP` sin `'unsafe-inline'` en `script-src`, `form-action 'none'`, `HSTS`, `X-Frame-Options = DENY`).
  3. Incorporar `aws_wafv2_web_acl` con grupos de reglas administradas OWASP sobre una distribución CloudFront adicional supondría un mínimo aproximado de **~$15+/mes** (WebACL + reglas + volumen de peticiones), incompatible con el objetivo FinOps de **~$0/mes** para un blog personal.
- **Criterio de revisión**: Si en el futuro se incorporan funciones SSR, APIs dinámicas o formularios con procesamiento en servidor, deberá desplegarse obligatoriamente CloudFront + `aws_wafv2_web_acl` en modo `Block` (`Prevention`).

---

## 4. Seguridad en la Cadena de Suministro (Supply Chain) y Validación de Entradas

- **Integridad de binarios y transporte TLS 1.2+ en compilación**:
  - Todas las descargas en `preBuild` utilizan `curl --proto '=https' --tlsv1.2 -fsSL`.
  - Para **Hugo Extended**, se descarga `hugo_<version>_checksums.txt`, se extrae determinísticamente el hash del tarball con `awk` verificando coincidencia única (`HUGO_MATCH_COUNT == 1`) y formato SHA-256 antes de ejecutar `sha256sum -c -` por ruta absoluta dentro de una subshell aislada de RVM (`( set -euo pipefail; unset -f cd ... )`), además de validar contra `HUGO_SHA256` si se define.
  - Tanto `DART_CACHE` como `HUGO_CACHE` almacenan el hash verificado en `.verified_sha256` para invalidar y revalidar automáticamente la caché si cambia `DART_SASS_SHA256` o `HUGO_SHA256`.
  - El bloque `check "supply_chain_dart_sass_sha256"` emite una advertencia no bloqueante si `dart_sass_sha256 == null`, recomendando fijar su SHA-256 en producción sin inventar valores no verificados.
- **Validación estricta en OpenTofu (`variables.tf`)**:
  - **100% de las variables** en raíz y en `modules/web` incluyen bloques `validation`:
    - `hugo_sha256` y `dart_sass_sha256`: `^[a-f0-9]{64}$` (hexadecimal en minúsculas de 64 caracteres, coherente con la salida estándar de `sha256sum`).
    - `kms_key_arn`: `^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/[A-Za-z0-9-]+$` (exige `:key/<key-id>` y rechaza `:alias/`, ya que CloudWatch Logs requiere el ARN directo de clave KMS).
    - Formato de región AWS, entornos permitidos, semver de Hugo/Dart Sass, ARNs de ACM en `us-east-1`/Secrets Manager y URL HTTPS de GitHub.

---

## 5. Observabilidad y Protección de Datos en Logs y Estado

- **CloudWatch Log Group**: `/aws/amplify/${var.app_name}` creado explícitamente en OpenTofu antes del despliegue para evitar retención infinita por defecto.
- **Retención controlada**: `14` días en `prod`/`staging` y `7` días en `dev`.
- **Cifrado en reposo**:
  - Por defecto utiliza el cifrado servidor gestionado por CloudWatch Logs ($0/mes).
  - Soporta clave gestionada por el cliente (**KMS CMK**) pasando `var.kms_key_arn` (`:key/<key-id>`).
- **Cifrado nativo de estado en OpenTofu (`>= 1.10.0`)**: `iac/encryption.tf.example` proporciona cifrado local de `terraform.tfstate` y ficheros de plan mediante `PBKDF2` + `AES-GCM` ($0/mes) o `aws_kms`.
- **Higiene de secretos en repositorio**: `.gitignore` excluye `*.tfstate*`, `*.tfvars*`, `*.tfplan*`, `.env*`, `*.pem`, `*.key` y `*secret*`; las variables de correo (`budget_notification_emails`) y token (`github_access_token`) están declaradas con `sensitive = true`.
