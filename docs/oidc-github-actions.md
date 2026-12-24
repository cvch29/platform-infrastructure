# OIDC de GitHub Actions hacia Azure

Documento de referencia del equipo DevSecOps. Explica cómo entran los workflows a Azure sin secretos, qué identidades y federated credentials existen, cómo se configuraron a mano las de herramientas (paso a paso), cómo verificarlas y diagnosticarlas, y las opciones a probar con custom properties de repositorio.

Estado al 24-12-2026. La operación de herramientas que usa este login está en [`platform-charts/docs/herramientas-plataforma.md`](https://github.com/cvch29/platform-charts/blob/main/docs/herramientas-plataforma.md).

## Contenido

1. [Cómo funciona el login](#1-cómo-funciona-el-login)
2. [Inventario de identidades y federated credentials](#2-inventario-de-identidades-y-federated-credentials)
3. [Configuración manual paso a paso: `id-tools-<env>`](#3-configuración-manual-paso-a-paso-id-tools-env)
4. [Agregar un AKS extra a un ambiente](#4-agregar-un-aks-extra-a-un-ambiente)
5. [Verificación](#5-verificación)
6. [Errores frecuentes](#6-errores-frecuentes)
7. [Límites del modelo actual](#7-límites-del-modelo-actual)
8. [Próxima prueba: OIDC con custom properties](#8-próxima-prueba-oidc-con-custom-properties) (resultado en [8.6](#86-resultado-de-la-primera-prueba-24-12-2026), controles en [8.7](#87-controles-quién-puede-obtener-el-token))
9. [Referencias](#9-referencias)

---

## 1. Cómo funciona el login

```
workflow (job con environment: platform-tools-dev, permissions: id-token: write)
   │ 1. GitHub emite un token OIDC firmado (issuer https://token.actions.githubusercontent.com)
   │    sub = repo:cvch29/platform-charts:environment:platform-tools-dev
   │    aud = api://AzureADTokenExchange
   ▼
azure-login (platform-actions/shared/azure-login → azure/login, auth-type oidc)
   │ 2. Presenta el token a Entra ID con el client ID de la identidad (secret AZURE_CLIENT_ID del environment)
   ▼
Entra ID
   │ 3. Busca en esa identidad una federated credential con el mismo issuer, subject y audience
   │ 4. Si coincide, entrega un access token de la identidad (sin secretos guardados en GitHub)
   ▼
aks-connect (platform-actions/shared/aks-connect)
   │ 5. az aks get-credentials (requiere Azure Kubernetes Service Cluster User Role)
   │ 6. kubelogin convert-kubeconfig -l azurecli
   ▼
kubectl / helm con los permisos de Kubernetes de la identidad
     (Azure Kubernetes Service RBAC Cluster Admin en el AKS)
```

Puntos clave:

- **El subject lo define el environment del job**, no el workflow. En un workflow reutilizable (`workflow_call`, como `tool-run.yml`), el token sale del run del repo que llama y el subject usa el environment del job del reutilizable. Para `platform-charts` sigue siendo `repo:cvch29/platform-charts:environment:platform-tools-<env>`.
- **Sin environment**, el subject es por rama o evento (`…:ref:refs/heads/main`, `…:pull_request`). Los workflows de herramientas siempre usan environment.
- **Formato con IDs inmutables**: según la configuración de la organización o del repo, el subject puede venir como `repo:cvch29@<owner_id>/platform-charts@<repo_id>:environment:…`. La federated credential debe tener exactamente ese formato. El subject real aparece en el log del step de Azure login cuando falla, y en las claims del token (sección 8.4).
- **Modo alternativo**: `AZURE_AUTH_TYPE=service-principal` usa client secret (`AZURE_CLIENT_SECRET`). No se usa en herramientas.

## 2. Inventario de identidades y federated credentials

### Identidades de pipelines (stack `identities`)

Grupo de recursos `rg-identities-<env>`, nombre `id-<clave>-<env>`. Roles por clave en `stacks/identities/main.tf`:

| Grant | Rol | Scope |
|---|---|---|
| `registry-push` | AcrPush | ACR |
| `aks-user` | Azure Kubernetes Service Cluster User Role | AKS del ambiente |
| `aks-deploy` | Azure Kubernetes Service RBAC Admin | AKS del ambiente |
| `aks-admin` | Azure Kubernetes Service RBAC Cluster Admin | AKS del ambiente |
| `functions` | Website Contributor | grupo de las Functions |
| `apim` | API Management Service Contributor | APIM |

| Ambiente | Identidades declaradas hoy |
|---|---|
| shared | `ci` = registry-push |
| dev | `deploy` = aks-user, aks-deploy, functions, apim · **`tools` = aks-user, aks-admin** |
| qa | `deploy` = aks-user, functions, apim |
| prod | `deploy` = aks-user, functions, apim |
| tools | — (sin stack `identities`) |

**Pendiente:** `id-tools-qa`, `id-tools-prod` e `id-tools-tools` no existen. Antes de operar herramientas en esos AKS hay que agregar `tools = ["aks-user", "aks-admin"]` en el bloque `identities` de `environments/<env>/terraform.tfvars` (y crear el stack `identities` en `tools`), o crearlas a mano.

### Quién crea cada federated credential

| Identidad | Federated credentials | Cómo se crean |
|---|---|---|
| `id-infra-plan-<env>`, `id-infra-apply-<env>` | `repo:cvch29/platform-infrastructure:environment:infra-<env>-plan` / `infra-<env>` | `scripts/bootstrap.sh` (opción `--repo-subject` para el formato con IDs) |
| `id-deploy-<env>`, `id-ci-shared` | Por repo de servicio: `…:environment:dev`, `…:environment:qa`, `…:environment:prod` y ramas de CI | Self-service `azure-federated-credentials` de `platform-selfservice` (Terraform, `terraform/azure/federated-credentials`). Formato con IDs por defecto; `OIDC_SUBJECT_IDS=false` para nombres |
| `id-tools-<env>` | `repo:cvch29/platform-charts:environment:platform-tools-<env>` y `repo:cvch29/platform-workflows:environment:platform-tools-<env>` | **A mano** (sección 3). El stack `identities` no las declara aunque el módulo `managed-identity` acepta `federated_credentials` |
| `id-wl-<servicio>-<env>` (stack `workload-identities`) | `system:serviceaccount:<namespace>:<servicio>` con issuer = OIDC del AKS | Terraform. No es OIDC de GitHub: es Workload Identity de los pods |

## 3. Configuración manual paso a paso: `id-tools-<env>`

Ejemplo para `dev`; para otro ambiente se cambia `dev` en todos los nombres. Todo se ejecuta con una cuenta con permisos sobre la suscripción y el grupo `rg-identities-<env>`.

### 3.1 La identidad y sus roles (Terraform)

En el bloque `identities` de `environments/dev/terraform.tfvars`:

```hcl
identities = {
  deploy = ["aks-user", "aks-deploy", "functions", "apim"]
  tools  = ["aks-user", "aks-admin"]
}
```

`infra-dev` con `stack: identities` y `command: apply` crea `id-tools-dev` en `rg-identities-dev` con *Cluster User Role* y *RBAC Cluster Admin* sobre el AKS de dev. Outputs: `client_ids.tools`, `principal_ids.tools`.

### 3.2 Datos de la identidad

```bash
az identity show -g rg-identities-dev -n id-tools-dev --query "{clientId:clientId, principalId:principalId, tenantId:tenantId}" -o table
az account show --query "{subscription:id, tenant:tenantId}" -o table
```

### 3.3 Federated credential para `platform-charts`

Usada por `tools-install`, `tools-diagnose` y los `tool-*`:

```bash
az identity federated-credential create -g rg-identities-dev --identity-name id-tools-dev \
  -n gh-platform-charts-platform-tools-dev \
  --issuer https://token.actions.githubusercontent.com \
  --subject repo:cvch29/platform-charts:environment:platform-tools-dev \
  --audiences api://AzureADTokenExchange
```

### 3.4 Federated credential para `platform-workflows`

Usada por `platform-tools-bootstrap` y `platform-tools-terraform`:

```bash
az identity federated-credential create -g rg-identities-dev --identity-name id-tools-dev \
  -n gh-platform-workflows-platform-tools-dev \
  --issuer https://token.actions.githubusercontent.com \
  --subject repo:cvch29/platform-workflows:environment:platform-tools-dev \
  --audiences api://AzureADTokenExchange
```

Para `platform-tools-terraform` la identidad necesita además *Storage Blob Data Contributor* sobre el contenedor del state.

Si el token llega con IDs (sección 1), el subject es `repo:cvch29@<owner_id>/platform-charts@<repo_id>:environment:platform-tools-dev`. Los IDs se obtienen con `gh api repos/cvch29/platform-charts --jq '.owner.id, .id'` o desde la UI.

### 3.5 Environment en GitHub

En cada repo (`platform-charts` y `platform-workflows`) → Settings → Environments → `platform-tools-dev`:

| Tipo | Nombre | Valor |
|---|---|---|
| secret | `AZURE_CLIENT_ID` | `clientId` de 3.2 |
| secret | `AZURE_TENANT_ID` | tenant |
| secret | `AZURE_SUBSCRIPTION_ID` | suscripción del AKS |
| protección (prod) | Required reviewers | equipo de plataforma |
| protección (opcional) | Deployment branches | `main` |

En `platform-charts`, la variable de repo `AKS_RESOURCE_GROUP_<ENV>` solo hace falta si el grupo del AKS no es `rg-aks-<env>`.

### 3.6 Prueba

`platform-charts` → Actions → `tool-istio` (o cualquier `tool-*`) → `cluster: aks-platform-dev`, `command: diagnose`. En el log:

- `Azure login · OIDC` termina sin error.
- `AKS credentials` imprime `Conectado a aks-platform-dev`.

## 4. Agregar un AKS extra a un ambiente

Un segundo AKS de dev (ej. `aks-platform-dev-02`) **no** necesita otra federated credential ni otro environment: comparte `id-tools-dev`. Solo hay que darle los dos roles sobre ese AKS:

```bash
AKS_ID=$(az aks show -g <rg> -n aks-platform-dev-02 --query id -o tsv)
PID=$(az identity show -g rg-identities-dev -n id-tools-dev --query principalId -o tsv)
for r in "Azure Kubernetes Service Cluster User Role" "Azure Kubernetes Service RBAC Cluster Admin"; do
  az role assignment create --assignee-object-id "${PID}" --assignee-principal-type ServicePrincipal --role "${r}" --scope "${AKS_ID}"
done
```

Si ese AKS está en otro grupo, en el workflow se pasa `resource-group`. Lo durable es declararlo en Terraform (scope extra en el stack `identities`).

## 5. Verificación

```bash
az identity federated-credential list -g rg-identities-dev --identity-name id-tools-dev \
  --query "[].{name:name, subject:subject, issuer:issuer}" -o table
PID=$(az identity show -g rg-identities-dev -n id-tools-dev --query principalId -o tsv)
az role assignment list --assignee "${PID}" --all --query "[].{role:roleDefinitionName, scope:scope}" -o table
```

Esperado: las dos federated credentials de la sección 3 y los dos roles sobre el AKS.

## 6. Errores frecuentes

| Error | Causa | Solución |
|---|---|---|
| `AADSTS700213: No matching federated identity record found for presented assertion subject …` | El subject del token no coincide con ninguna federated credential (otro environment, otro repo, formato con IDs o sin IDs) | Comparar el subject del log con `federated-credential list` y crear la que falta |
| `Unable to get ACTIONS_ID_TOKEN_REQUEST_URL` | El job no tiene `permissions: id-token: write` (en un reutilizable, también el job que llama) | Agregar el permiso |
| `client-id, tenant-id y subscription-id deben ser UUID` | Falta algún secret en el environment o el job no tiene environment | Revisar el environment `platform-tools-<env>` |
| `az aks get-credentials` → `AuthorizationFailed` | Falta *Cluster User Role* en ese AKS, o el grupo o el nombre están mal | Sección 4; revisar `cluster` y `resource-group` |
| `kubectl` → `Forbidden` | Falta *RBAC Cluster Admin* (o el rol no propagó, puede tardar minutos) | Sección 4 |
| `No se puede deducir el ambiente de …` | El nombre del AKS no termina en `-dev`, `-qa`, `-prod` o `-tools` | Usar el nombre real del AKS |

## 7. Límites del modelo actual

- **20 federated credentials por identidad** (límite de Azure). Con una credencial por repo y environment, `id-deploy-dev` admite como mucho ~20 repos de servicio (menos si se suman ramas de CI). Es la razón principal para probar otro modelo.
- **Una credencial por combinación exacta** (repo, environment): cada repo nuevo requiere correr el self-service.
- **Sin agrupación por tribu o squad**: todas las tribus comparten `id-deploy-<env>`; no hay mínimo privilegio por equipo.
- **Manuales**: las de `id-tools-<env>` no están en Terraform.

## 8. Próxima prueba: OIDC con custom properties

### 8.1 Qué ofrece hoy cada lado

**GitHub**

- Las custom properties de repositorio definidas a nivel organización o enterprise se pueden **incluir como claims** del token OIDC, con prefijo `repo_property_` (ej. `repo_property_tribu`). Disponible desde el 12-03-2026; ni el changelog ni la documentación lo marcan como preview.
- La inclusión la eligen los admins de la organización o del enterprise: por API (`POST /orgs/{org}/actions/oidc/customization/properties/repo`) o desde la página de configuración de OIDC en los settings de Actions. **Solo esa página está en public preview**; la API no.
- El **subject** se puede personalizar con una plantilla de claims (`include_claim_keys`) a nivel organización o repo, usando el nombre completo de la claim. Ejemplo de la documentación: `"include_claim_keys": ["repo_property_workspace_id"]` produce `"sub": "repo_property_workspace_id:ws-abc123"`.
- No está documentado en qué planes está disponible (la documentación habla de admins de organización y enterprise). Confirmarlo en la prueba.
- Las custom properties de la organización ya existen: `tribu`, `squad` (texto), `family`, `stack`, `branching` (listas cerradas), **editables solo por la organización** (`github-org-custom-properties`). Esto importa: si un equipo pudiera cambiar su propia `tribu`, podría obtener acceso de otra tribu.

**Entra ID**

- **Federated credential clásica**: coincidencia exacta del subject. Funciona con cualquier subject personalizado.
- **Flexible federated identity credentials** (preview): una expresión de coincidencia sobre claims, con comodines, en lugar de un subject fijo. Para GitHub exige combinar `sub` con una claim inmutable (`repository_id` o `repository_owner_id`). Se gestiona solo con Microsoft Graph o el portal. La documentación es inconsistente sobre si aplica a managed identities o solo a app registrations: **verificarlo es el primer paso de la prueba**.

### 8.2 Opciones a comparar

| Opción | Subject / coincidencia | Credenciales en Azure | Mínimo privilegio | Riesgos y requisitos |
|---|---|---|---|---|
| **A. Actual** | `repo:<org>[@id]/<repo>[@id]:environment:<env>` exacto | 1 por repo y environment (límite 20 por identidad) | Por identidad compartida | Escala mal; self-service por cada repo |
| **B. Subject con custom property** | Plantilla de org, ej. `include_claim_keys: ["repository_owner_id", "repo_property_tribu", "context"]` → `repository_owner_id:<id>:repo_property_tribu:pagos:environment:dev` | 1 por tribu y environment | Por tribu (con identidades por tribu) | Cambiar la plantilla de org afecta a **todos** los repos de la org: los subjects actuales dejan de coincidir. Se puede aplicar repo por repo (`use_default: false`) durante la transición |
| **C. Flexible FIC** | Expresión, ej. `claims['sub'] matches 'repo:cvch29/*:environment:dev' and claims['repository_owner_id'] eq '<id>'`, o con `repo_property_tribu` | 1 por patrón | Por patrón | Preview; soporte en managed identity por confirmar; sin soporte en el provider de Terraform (a confirmar); más fácil equivocarse con comodines amplios |
| **D. B o C + identidades por tribu** | Como B o C | `id-deploy-<tribu>-<env>` con roles solo sobre los recursos de la tribu | El mejor | Más identidades y roles que mantener; mapear recursos por tribu |
| **E. Restringir al workflow central** | Incluir `job_workflow_ref` en el subject (o en la expresión) para aceptar solo los reutilizables de `platform-workflows@main` | Igual que B o C | Además impide que un repo use la identidad con un workflow propio | Se combina con B, C o D |

### 8.3 Plan de prueba sugerido

Guía práctica con comandos y workflow de la opción B (y E opcional): [oidc-lab-custom-properties.md](oidc-lab-custom-properties.md).

Usar un repo de prueba y una identidad de prueba (`id-oidc-lab-dev`) sin roles, o solo con *Reader* sobre un grupo vacío, para no afectar las credenciales actuales.

1. **Claims disponibles.** En el repo de prueba, un workflow con `permissions: id-token: write` que pide el token y muestra solo el payload decodificado (nunca el token completo; ver 8.4). Anotar `sub`, `repository_id`, `repository_owner_id`, `job_workflow_ref` y si aparecen las `repo_property_*`.
2. **Incluir custom properties.** Como admin de la organización, incluir `tribu` (y, si sirve, `squad`) en el token, por API (`POST /orgs/cvch29/actions/oidc/customization/properties/repo`) o desde la página de settings (preview). Repetir el paso 1 y confirmar las claims `repo_property_tribu`.
3. **Opción B en un solo repo.** Plantilla de subject a nivel **repo** (`PUT /repos/{owner}/{repo}/actions/oidc/customization/sub` con `use_default: false` e `include_claim_keys`), sin tocar la de la organización. Repetir el paso 1 y anotar el `sub` resultante.
4. **Credencial clásica con ese subject** en `id-oidc-lab-dev` y login con `azure-login`. Resultado esperado: OK.
5. **Prueba negativa.** Cambiar la `tribu` del repo de prueba (solo la organización puede hacerlo) y confirmar que el login falla (`AADSTS700213`).
6. **Opción C.** Crear una flexible FIC con Graph sobre `id-oidc-lab-dev`. Si Azure la rechaza para managed identity, repetir con una app registration de prueba. Probar una expresión con comodín y `repository_owner_id`, y una con `repo_property_tribu`.
7. **Opción E.** Agregar `job_workflow_ref` a la plantilla del paso 3 y confirmar que solo un workflow reutilizable de `platform-workflows` obtiene acceso.
8. **Registrar resultados** en una tabla por opción: funciona o no, formato exacto del subject, cómo se gestiona (Terraform, Graph, portal), impacto en los repos existentes y plan de migración.

### 8.4 Ver las claims del token sin exponerlo

```yaml
permissions:
  id-token: write
  contents: read
steps:
  - name: Claims OIDC
    run: |
      set -euo pipefail
      T=$(curl -sS -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=api://AzureADTokenExchange" | jq -r .value)
      P=$(cut -d. -f2 <<< "$T" | tr '_-' '/+')
      while (( ${#P} % 4 )); do P+="="; done
      base64 -d <<< "$P" | jq '{sub, aud, repository, repository_id, repository_owner_id, environment, job_workflow_ref} + with_entries(select(.key | startswith("repo_property_")))'
```

Solo se imprime el payload (claims públicas del token), nunca el token ni la firma. El token vence en minutos y solo sirve para la audiencia pedida, pero igual no se muestra.

### 8.5 Criterios para decidir

- ¿Elimina el límite de 20 credenciales por identidad para el crecimiento esperado de repos?
- ¿Se puede gestionar como código (Terraform o self-service) y auditar?
- ¿Quién puede cambiar las claims de las que depende el acceso? (Las custom properties deben seguir siendo editables solo por la organización.)
- ¿Qué pasa con los repos existentes durante la migración? (Plantilla por repo primero, organización al final.)
- ¿Está en preview alguna pieza crítica? Si es así, ¿qué plan de salida hay?

### 8.6 Resultado de la primera prueba (24-12-2026)

Opción B probada en `app-saveio-android` (tribu `canales`): la claim `repo_property_tribu` aparece en el token, la plantilla por repo genera `repository_owner_id:192062919:repo_property_tribu:canales:environment:lab-dev` y una federated credential con ese subject permite el login sin mencionar el repo. Opción E también probada: con `job_workflow_ref` en el `sub`, solo el workflow reutilizable de `platform-workflows` obtiene la identidad; un workflow propio del repo con la misma tribu y environment es rechazado (`AADSTS700213`). Con `tribu` + `squad` en el `sub` (más `job_workflow_ref`), una credencial por squad da acceso solo desde el workflow central (sección 10.13 del laboratorio). Pendientes: otro squad, texto libre y `squad` vacío (10.13, pasos 6 a 8), prueba negativa de tribu, restricción de ramas del environment (control A), segundo repo de la misma tribu y reversión. Detalle completo en [oidc-lab-custom-properties.md](oidc-lab-custom-properties.md#10-ejecución-real-en-app-saveio-android-24-12-2026).

### 8.7 Controles: quién puede obtener el token

GitHub ejecuta un workflow desde la rama donde ocurre el evento, no solo desde `main`:

| Disparador | De dónde lee GitHub el workflow |
|---|---|
| `push` | Del commit subido, en cualquier rama que cumpla el filtro `branches:` |
| `pull_request` | Del commit de merge del PR (la rama del PR) |
| `workflow_dispatch` | De la rama elegida al ejecutarlo; el botón solo aparece si el workflow existe en la rama por defecto |
| `schedule` | Solo de la rama por defecto |

Consecuencia: **cualquier persona con escritura en un repo puede subir una rama con un workflow propio y pedir un token OIDC**. Si ese job usa un environment sin restricciones, el token sale con `environment:<nombre>` y coincide con las federated credentials de ese environment. Con el modelo por tribu el alcance crece: cualquier repo de la tribu podría hacerlo. Se comprobó en el laboratorio: el workflow `oidc-lab` corrió y obtuvo la identidad desde la rama `oidc-lab`, porque `lab-dev` no tiene reglas.

Controles, de más débil a más fuerte (se combinan):

| Control | Qué impide | Dónde |
|---|---|---|
| Environment con **Deployment branches and tags** (ej. `dev` solo `main`, `qa` solo `release/**`, `prod` solo tags `v*`) | Que un job de otra rama use el environment: no recibe sus secrets ni un token con `environment:<nombre>` | Settings → Environments del repo (o self-service `github-repo-environments`) |
| **Required reviewers** en el environment | Que un job use el environment sin aprobación | Ídem; obligatorio en prod |
| **Rulesets / CODEOWNERS** sobre `.github/workflows/**` | Que se cambien los workflows de `main` sin revisión de plataforma | Rulesets de la organización |
| **`job_workflow_ref` en el `sub`** (opción E) | Que un workflow propio del repo obtenga la identidad, aunque use el environment correcto: solo coincide el token pedido por un workflow reutilizable concreto de `platform-workflows` en una referencia concreta (`@refs/heads/main` o un tag) | Plantilla de subject + federated credential |

Recomendación para el modelo por tribu: environments con ramas permitidas y reviewers en prod, rulesets sobre los workflows y `job_workflow_ref` en el `sub`. Con las tres capas, el token que da acceso solo se obtiene desde un workflow central aprobado, en una rama aprobada y, en prod, con aprobación humana.

Pruebas: [laboratorio, sección 10.11](oidc-lab-custom-properties.md#1011-prueba-de-controles).

## 9. Referencias

- GitHub: [OIDC token claims (sección «Including repository custom properties in OIDC tokens»)](https://docs.github.com/en/actions/reference/security/oidc), [API REST de OIDC (plantillas de subject)](https://docs.github.com/en/rest/actions/oidc), [Changelog: OIDC tokens con custom properties](https://github.blog/changelog/2026-03-12-actions-oidc-tokens-now-support-repository-custom-properties)
- Microsoft Entra: [Flexible federated identity credentials (preview)](https://learn.microsoft.com/entra/workload-id/workload-identities-flexible-federated-identity-credentials), [Configurar una flexible FIC](https://learn.microsoft.com/en-us/entra/workload-id/workload-identities-set-up-flexible-federated-identity-credential), [Subjects inmutables de GitHub](https://learn.microsoft.com/entra/workload-id/workload-identities-github-immutable-subjects)
- Código: `platform-actions/shared/azure-login`, `platform-actions/shared/aks-connect`, `stacks/identities`, `scripts/bootstrap.sh`, `platform-selfservice/terraform/azure/federated-credentials`
