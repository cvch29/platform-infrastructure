# Laboratorio: OIDC con custom properties

Guía práctica para probar la opción B de [oidc-github-actions.md](oidc-github-actions.md#82-opciones-a-comparar): subject del token con la custom property `tribu` y una federated credential por tribu en Azure. Todo se hace en un repo y una identidad de laboratorio, sin tocar las credenciales actuales.

**Ejecutada el 24-12-2026 en `app-saveio-android`**: procedimiento real, valores observados y resultados en la [sección 10](#10-ejecución-real-en-app-saveio-android-24-12-2026).

## Qué se va a demostrar

1. El token trae la claim `repo_property_tribu`.
2. Con una plantilla de subject **a nivel repo**, el `sub` deja de depender del nombre del repo y pasa a depender de la tribu.
3. Una sola federated credential (`tribu` + environment) da acceso a cualquier repo de esa tribu.
4. Un repo de otra tribu, o el mismo repo con otra tribu, **no** obtiene acceso.

## Precauciones

- **No cambiar la plantilla de subject de la organización** (`PUT /orgs/{org}/actions/oidc/customization/sub`): cambia el `sub` de todos los repos y rompe todas las federated credentials actuales. En la prueba solo se usa la plantilla por repo.
- Incluir una custom property en el token a nivel organización **agrega** una claim a todos los tokens, pero no cambia el `sub` de nadie. Es seguro.
- El token de GitHub para la API lo exportas tú en tu terminal (`GH_TOKEN`). No lo pegues en chats, issues ni archivos.
- La identidad de laboratorio solo tiene *Reader* sobre un grupo vacío.

## 0. Requisitos

| Qué | Para qué |
|---|---|
| Admin de la organización `cvch29` | Incluir la custom property en el token |
| PAT classic con `admin:org` y `repo` (o `read:org` para consultar) en `GH_TOKEN` | Llamadas a la API |
| Permisos en la suscripción de dev para crear un grupo, una identidad y un rol | Lado Azure |
| Dos repos de laboratorio, ej. `oidc-lab-a` y `oidc-lab-b` | Prueba positiva y negativa |

Variables de la terminal para los comandos de abajo:

```bash
export GH_TOKEN=<tu PAT, escrito solo en tu terminal>
ORG=cvch29
API=(-H "Authorization: Bearer ${GH_TOKEN}" -H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2026-03-10")
```

## 1. Repos de laboratorio

1. Crear `oidc-lab-a` y `oidc-lab-b` (privados), con `github-repo-create` o desde la UI.
2. Custom property `tribu`: `oidc-lab-a` = `tribu-lab-1`, `oidc-lab-b` = `tribu-lab-2` (Settings de la organización → Custom properties, o el self-service).
3. En cada repo, environment `lab-dev` (sin reviewers).
4. En cada repo, `.github/workflows/oidc-lab.yml` con el contenido de la sección 7.

## 2. Lado Azure

```bash
az group create -n rg-oidc-lab -l eastus2 -o none
az identity create -g rg-oidc-lab -n id-oidc-lab-dev -o none
PID=$(az identity show -g rg-oidc-lab -n id-oidc-lab-dev --query principalId -o tsv)
RG_ID=$(az group show -n rg-oidc-lab --query id -o tsv)
az role assignment create --assignee-object-id "${PID}" --assignee-principal-type ServicePrincipal --role Reader --scope "${RG_ID}" -o none
az identity show -g rg-oidc-lab -n id-oidc-lab-dev --query "{clientId:clientId, tenantId:tenantId}" -o table
az account show --query id -o tsv
```

En el environment `lab-dev` de **ambos** repos: secrets `AZURE_CLIENT_ID` (de la identidad), `AZURE_TENANT_ID` y `AZURE_SUBSCRIPTION_ID`.

## 3. Línea base (modelo actual)

1. Correr `oidc-lab` en `oidc-lab-a` con `login: false`. En el step «Claims OIDC», anotar `sub`: será `repo:cvch29/oidc-lab-a:environment:lab-dev` (o el formato con IDs).
2. Crear la credencial clásica con **ese** subject exacto:

   ```bash
   az identity federated-credential create -g rg-oidc-lab --identity-name id-oidc-lab-dev -n lab-a-default \
     --issuer https://token.actions.githubusercontent.com --audiences api://AzureADTokenExchange \
     --subject "<sub anotado>"
   ```

3. Correr con `login: true`: debe terminar con `az account show`. En `oidc-lab-b` debe fallar con `AADSTS700213`, porque esa credencial es solo del repo A.

## 4. Incluir `tribu` en el token

```bash
curl -sS -X POST "${API[@]}" "https://api.github.com/orgs/${ORG}/actions/oidc/customization/properties/repo" \
  -d '{"custom_property_name":"tribu"}'
curl -sS "${API[@]}" "https://api.github.com/orgs/${ORG}/actions/oidc/customization/properties/repo"
```

Esperado: `201` y luego la lista con `tribu`. `422` significa que ya estaba incluida. También se puede hacer desde la página de OIDC en los settings de Actions de la organización (en public preview).

Correr `oidc-lab` con `login: false` en `oidc-lab-a`: el step «Claims OIDC» debe mostrar `"repo_property_tribu": "tribu-lab-1"`. El `sub` no cambia.

## 5. Plantilla de subject por repo

En los dos repos de laboratorio, y **solo** en ellos:

```bash
for R in oidc-lab-a oidc-lab-b; do
  curl -sS -X PUT "${API[@]}" "https://api.github.com/repos/${ORG}/${R}/actions/oidc/customization/sub" \
    -d '{"use_default":false,"include_claim_keys":["repository_owner_id","repo_property_tribu","context"]}'
  curl -sS "${API[@]}" "https://api.github.com/repos/${ORG}/${R}/actions/oidc/customization/sub"
done
```

- `repository_owner_id` amarra el subject a la organización (ID inmutable): otro owner con una tribu del mismo nombre no coincide.
- `repo_property_tribu` es la claim de la custom property.
- `context` agrega el environment (`environment:lab-dev`).

Correr `oidc-lab` con `login: false` en `oidc-lab-a` y anotar el `sub` nuevo. Debería ser parecido a `repository_owner_id:<id>:repo_property_tribu:tribu-lab-1:environment:lab-dev`, pero **el formato que vale es el que muestre el step**.

## 6. Credencial por tribu y pruebas

```bash
az identity federated-credential create -g rg-oidc-lab --identity-name id-oidc-lab-dev -n tribu-lab-1-lab-dev \
  --issuer https://token.actions.githubusercontent.com --audiences api://AzureADTokenExchange \
  --subject "<sub nuevo de oidc-lab-a>"
```

| # | Prueba | Esperado |
|---|---|---|
| 1 | `oidc-lab-a` (`tribu-lab-1`), `login: true` | OK |
| 2 | `oidc-lab-b` (`tribu-lab-2`), `login: true` | Falla `AADSTS700213` |
| 3 | Cambiar `oidc-lab-b` a `tribu-lab-1` y volver a correr | OK, sin crear otra credencial |
| 4 | Devolver `oidc-lab-b` a `tribu-lab-2` | Falla de nuevo |
| 5 | Un job sin environment en `oidc-lab-a` | Falla (el `context` es la rama, no `environment:lab-dev`) |
| 6 | Quitar la plantilla de `oidc-lab-a` (sección 8) y correr | Falla con la credencial de tribu; funciona con `lab-a-default` |
| 7 | Una persona sin admin de organización intenta cambiar `tribu` en un repo | No puede (la propiedad es editable solo por la organización) |

La prueba 3 es la que demuestra el beneficio: una credencial por tribu y environment, no por repo.

### Opcional: restringir al workflow central (opción E)

Repetir la sección 5 con `["repository_owner_id","repo_property_tribu","context","job_workflow_ref"]` y llamar al login desde un workflow reutilizable de otro repo. El `sub` incluirá la referencia del workflow reutilizable (`<org>/<repo>/.github/workflows/<archivo>@<ref>`). Solo ese workflow coincide con la credencial.

## 7. Workflow de laboratorio

`.github/workflows/oidc-lab.yml` en cada repo de laboratorio:

```yaml
name: oidc-lab

on:
  workflow_dispatch:
    inputs:
      login:
        description: "Probar el login a Azure (false = solo mostrar las claims del token)"
        type: boolean
        default: true

permissions:
  contents: read

jobs:
  lab:
    runs-on: ubuntu-24.04
    environment: lab-dev
    permissions:
      contents: read
      id-token: write
    steps:
      - name: Claims OIDC
        run: |
          set -euo pipefail
          T=$(curl -sS -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=api://AzureADTokenExchange" | jq -r .value)
          P=$(cut -d. -f2 <<< "$T" | tr '_-' '/+')
          while (( ${#P} % 4 )); do P+="="; done
          base64 -d <<< "$P" | jq '{sub, aud, repository, repository_id, repository_owner_id, environment, job_workflow_ref} + with_entries(select(.key | startswith("repo_property_")))'

      - name: Azure login
        if: inputs.login
        uses: azure/login@a641126d1b8aa4d1fa005f4f92df94a3a4c4c906 # v3.1.0
        with:
          client-id: ${{ secrets.AZURE_CLIENT_ID }}
          tenant-id: ${{ secrets.AZURE_TENANT_ID }}
          subscription-id: ${{ secrets.AZURE_SUBSCRIPTION_ID }}

      - name: Identity
        if: inputs.login
        run: az account show --query "{subscription:id, identity:user.name}" -o table
```

Solo se imprime el payload decodificado (claims), nunca el token ni su firma.

## 8. Limpieza

```bash
for R in oidc-lab-a oidc-lab-b; do
  curl -sS -X PUT "${API[@]}" "https://api.github.com/repos/${ORG}/${R}/actions/oidc/customization/sub" -d '{"use_default":true}'
done
curl -sS -X DELETE "${API[@]}" "https://api.github.com/orgs/${ORG}/actions/oidc/customization/properties/repo/tribu"
az group delete -n rg-oidc-lab --yes
unset GH_TOKEN
```

Quitar la inclusión de `tribu` es opcional: si se va a adoptar la opción, conviene dejarla.

## 9. Registro de resultados

| Pregunta | Resultado |
|---|---|
| ¿Aparece `repo_property_tribu` en el token? | |
| `sub` exacto con la plantilla por repo | |
| ¿Funcionó la credencial por tribu en otro repo de la misma tribu (prueba 3)? | |
| ¿Falló con otra tribu (pruebas 2 y 4)? | |
| ¿Falló sin environment (prueba 5)? | |
| ¿Quién puede cambiar `tribu`? (prueba 7) | |
| ¿Funcionó `job_workflow_ref` (opcional)? | |
| Plan disponible (¿lo permitió la organización?) | |

Con los resultados se decide en [oidc-github-actions.md](oidc-github-actions.md#85-criterios-para-decidir): si se adopta, el siguiente paso es diseñar la migración (plantilla por repo con el self-service, credenciales por tribu en Terraform y, al final, la plantilla de organización).

## 10. Ejecución real en `app-saveio-android` (24-12-2026)

La prueba se hizo en un repo real, `cvch29/app-saveio-android` (tribu `canales`), en lugar de los repos de laboratorio. Esta sección registra el procedimiento tal como se ejecutó, los valores observados y lo que queda por hacer.

### 10.1 Riesgos del repo real y cómo se acotaron

| Pieza de saveio-android | Usa el token OIDC | Riesgo mientras la plantilla del repo está cambiada |
|---|---|---|
| `workflow-dev` (push a `main`) | Sí: GCP Workload Identity Federation (Firebase App Distribution) y atestaciones. Azure no: `secrets-provider` por defecto es `hv` | Si el WIF de GCP filtra por `sub`, la distribución falla |
| `workflow-pr` (PR y nocturno 05:25 UTC) | Sí, en algunos jobs | Ídem |
| `workflow-qa` (push a `release/**`) y `workflow-prod` | Sí | Ídem |

Medidas: todo en una rama `oidc-lab` que no se mergea (no dispara ningún pipeline del repo), environment nuevo `lab-dev`, identidad de laboratorio sin permisos útiles y ventana corta sin merges a `main` ni `release/**`, lejos de las 05:25 UTC. La plantilla se revierte el mismo día (10.8).

### 10.2 Azure

```bash
az group create -n rg-oidc-lab -l eastus2 -o none
az identity create -g rg-oidc-lab -n id-oidc-lab-dev -o none
PID=$(az identity show -g rg-oidc-lab -n id-oidc-lab-dev --query principalId -o tsv)
RG_ID=$(az group show -n rg-oidc-lab --query id -o tsv)
az role assignment create --assignee-object-id "${PID}" --assignee-principal-type ServicePrincipal --role Reader --scope "${RG_ID}" -o none
```

Sin el rol *Reader*, el intercambio OIDC funciona pero `azure/login` falla con «No subscriptions found».

| Dato | Valor |
|---|---|
| Identidad | `id-oidc-lab-dev` en `rg-oidc-lab` |
| `AZURE_CLIENT_ID` | client ID de `id-oidc-lab-dev` (`az identity show -g rg-oidc-lab -n id-oidc-lab-dev --query clientId -o tsv`) |
| `AZURE_TENANT_ID` | `349ca186-6d72-4e21-9798-0707d7bf127c` |
| `AZURE_SUBSCRIPTION_ID` | suscripción de dev (`az account show --query id -o tsv`) |

### 10.3 GitHub: environment y workflow

1. saveio-android → Settings → Environments → `lab-dev` (sin reviewers) con los tres secrets de 10.2.
2. Rama `oidc-lab` con `.github/workflows/oidc-lab.yml`. Se dispara con **push a la rama** porque `workflow_dispatch` solo aparece en la UI para workflows de la rama por defecto, y mergear a `main` habría disparado `workflow-dev`. Para repetir: **Re-run jobs**.

```yaml
name: oidc-lab

on:
  push:
    branches: [oidc-lab]

permissions:
  contents: read

jobs:
  lab:
    runs-on: ubuntu-24.04
    environment: lab-dev
    permissions:
      contents: read
      id-token: write
    steps:
      - name: Claims OIDC
        run: |
          set -euo pipefail
          T=$(curl -sS -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=api://AzureADTokenExchange" | jq -r .value)
          P=$(cut -d. -f2 <<< "$T" | tr '_-' '/+')
          while (( ${#P} % 4 )); do P+="="; done
          base64 -d <<< "$P" | jq '{sub, aud, repository, repository_id, repository_owner_id, environment, job_workflow_ref} + with_entries(select(.key | startswith("repo_property_")))'

      - name: Azure login
        id: login
        continue-on-error: true
        uses: azure/login@a641126d1b8aa4d1fa005f4f92df94a3a4c4c906 # v3.1.0
        with:
          client-id: ${{ secrets.AZURE_CLIENT_ID }}
          tenant-id: ${{ secrets.AZURE_TENANT_ID }}
          subscription-id: ${{ secrets.AZURE_SUBSCRIPTION_ID }}

      - name: Resultado
        env:
          OUTCOME: ${{ steps.login.outcome }}
        run: |
          echo "### Login: $OUTCOME" >> "$GITHUB_STEP_SUMMARY"
          [[ "$OUTCOME" != success ]] || az account show --query "{subscription:id, identity:user.name}" -o table
```

`azure/login` también imprime el subject que presenta («Federated token details: subject claim …»), útil para comparar con la federated credential.

### 10.4 Línea base: token sin cambios

Primer run, sin credencial. Claims observadas:

```json
{
  "sub": "repo:cvch29@192062919/app-saveio-android@1505044631:environment:lab-dev",
  "aud": "api://AzureADTokenExchange",
  "repository": "cvch29/app-saveio-android",
  "repository_id": "1505044631",
  "repository_owner_id": "192062919",
  "environment": "lab-dev",
  "job_workflow_ref": "cvch29/app-saveio-android/.github/workflows/oidc-lab.yml@refs/heads/oidc-lab"
}
```

Error de Azure, esperado:

```
AADSTS700213: No matching federated identity record found for presented assertion subject
'repo:cvch29@192062919/app-saveio-android@1505044631:environment:lab-dev'.
```

Hallazgo: el repo ya usa el **formato de subject con IDs inmutables** (`repo:<org>@<owner_id>/<repo>@<repo_id>:…`) aunque la casilla «Use immutable subject claim» de la organización está desmarcada. Las credenciales se crean siempre con el `sub` que muestra el log, no con el que se supone.

Credencial de línea base:

```bash
az identity federated-credential create -g rg-oidc-lab --identity-name id-oidc-lab-dev -n saveio-default \
  --issuer https://token.actions.githubusercontent.com --audiences api://AzureADTokenExchange \
  --subject "repo:cvch29@192062919/app-saveio-android@1505044631:environment:lab-dev"
```

Re-run: **Login: success**.

### 10.5 Incluir `tribu` en el token (organización)

Se hizo desde la UI: Organization → **Settings** → **Actions** → **OIDC** («OIDC configuration»), sección **Custom property claims** → seleccionar `tribu` → **Save custom property claims**. Equivale a:

```bash
curl -sS -X POST "${API[@]}" "https://api.github.com/orgs/cvch29/actions/oidc/customization/properties/repo" -d '{"custom_property_name":"tribu"}'
```

La misma página tiene arriba la sección **Subject claim**: es la plantilla de **toda la organización**. No se toca ni se guarda (cambiaría el `sub` de todos los repos). El texto `repo, context, ref` que muestra el campo es un ejemplo, no la plantilla activa: si lo fuera, el `sub` observado incluiría `ref:`.

Re-run: aparece la claim y el `sub` no cambia; el login sigue en success.

```json
{
  "sub": "repo:cvch29@192062919/app-saveio-android@1505044631:environment:lab-dev",
  "repo_property_tribu": "canales"
}
```

### 10.6 Plantilla de subject solo en el repo

```bash
curl -sS -X PUT "${API[@]}" "https://api.github.com/repos/cvch29/app-saveio-android/actions/oidc/customization/sub" \
  -d '{"use_default":false,"include_claim_keys":["repository_owner_id","repo_property_tribu","context"]}'
curl -sS "${API[@]}" "https://api.github.com/repos/cvch29/app-saveio-android/actions/oidc/customization/sub"
```

Re-run: `sub` nuevo, sin el nombre del repo; el login falla con `AADSTS700213` (esperado, `saveio-default` tiene el subject viejo).

```json
{
  "sub": "repository_owner_id:192062919:repo_property_tribu:canales:environment:lab-dev",
  "repository": "cvch29/app-saveio-android",
  "repository_owner_id": "192062919",
  "environment": "lab-dev",
  "repo_property_tribu": "canales"
}
```

Formato confirmado: `<clave>:<valor>` por cada clave de `include_claim_keys`, en el mismo orden, unidos con `:`; `context` aporta `environment:<nombre>`.

### 10.7 Credencial por tribu

```bash
az identity federated-credential create -g rg-oidc-lab --identity-name id-oidc-lab-dev -n canales-lab-dev \
  --issuer https://token.actions.githubusercontent.com --audiences api://AzureADTokenExchange \
  --subject "repository_owner_id:192062919:repo_property_tribu:canales:environment:lab-dev"
```

Re-run: **Login: success**. La credencial no menciona ningún repo: cualquier repo de la organización con `tribu = canales`, la misma plantilla y un job en el environment `lab-dev` obtiene esta identidad.

### 10.8 Pasos que cierran la prueba

1. **Prueba negativa**: cambiar temporalmente la `tribu` de saveio-android (ej. `canales-test`) → Re-run → debe fallar con `AADSTS700213` y el `sub` mostrar la otra tribu → devolver `canales` → Re-run → success.
2. **Revertir la plantilla del repo** (obligatorio, por los pipelines del repo):

   ```bash
   curl -sS -X PUT "${API[@]}" "https://api.github.com/repos/cvch29/app-saveio-android/actions/oidc/customization/sub" -d '{"use_default":true}'
   ```

   Re-run: el `sub` vuelve a `repo:cvch29@192062919/app-saveio-android@1505044631:environment:lab-dev` y entra por `saveio-default`.
3. **Limpieza**: borrar la rama `oidc-lab`, el environment `lab-dev` y `rg-oidc-lab` (`az group delete -n rg-oidc-lab --yes`), y `unset GH_TOKEN`. La inclusión de `tribu` en el token puede quedar (solo agrega una claim).

### 10.9 Resultados

| Pregunta | Resultado |
|---|---|
| ¿Aparece `repo_property_tribu` en el token? | **Sí**: `"repo_property_tribu": "canales"` |
| ¿Incluir la property cambia el `sub`? | **No** |
| `sub` con la plantilla por repo | `repository_owner_id:192062919:repo_property_tribu:canales:environment:lab-dev` |
| ¿Login con la credencial por tribu? | **Sí** |
| ¿La credencial por repo deja de servir con la plantilla? | **Sí** (`AADSTS700213`), como se esperaba |
| ¿Se puede configurar sin API? | **Sí** para la inclusión de la property (Settings → Actions → OIDC de la organización). La plantilla del repo se aplicó por API |
| ¿Falla con otra tribu? (10.8.1) | Pendiente de registrar |
| ¿Vuelve todo a la normalidad al revertir? (10.8.2) | Pendiente de registrar |
| ¿Funciona con un segundo repo de la misma tribu sin crear credenciales? | Pendiente (siguiente prueba) |
| ¿Funciona `job_workflow_ref` (opción E)? | **Sí** (ver 10.11 B) |

### 10.10 Conclusiones y siguientes pruebas

- La **opción B funciona** con piezas que no están en preview: la claim `repo_property_*` y la plantilla de subject por repo son API estables; solo la página de settings está en preview, y no es necesaria.
- Una credencial por **tribu y environment** reemplaza a una por **repo y environment**: con N repos de una tribu se pasa de N credenciales a 1 por environment, lo que elimina el límite práctico de 20 repos por identidad.
- El acceso depende de quién puede cambiar `tribu`: hoy solo la organización. Esa regla es parte del control de seguridad y debe mantenerse.
- Migrar un repo cambia su `sub`: todas sus credenciales actuales (Azure, y posiblemente el WIF de GCP de las apps móviles) dejan de coincidir. Antes de migrar repos reales hay que revisar el attribute mapping / condition del WIF de GCP.
- Siguientes pruebas: un **segundo repo** de `canales` con la misma plantilla (debe entrar sin crear credenciales), un repo de **otra tribu** (debe fallar) y la **opción E** (`job_workflow_ref`) para limitar el acceso a los workflows de `platform-workflows`.

### 10.11 Prueba de controles

Por qué hace falta: el workflow `oidc-lab` se ejecutó y obtuvo la identidad **desde una rama distinta de `main`**. GitHub lee el workflow del commit del evento (`push` a `oidc-lab`), y `lab-dev` no tiene reglas. Cualquiera con escritura en un repo de la tribu podría hacer lo mismo. Detalle de los controles en [oidc-github-actions.md, 8.7](oidc-github-actions.md#87-controles-quién-puede-obtener-el-token).

#### A. Restringir el environment a una rama

1. saveio-android → Settings → Environments → `lab-dev` → **Deployment branches and tags** → **Selected branches and tags** → solo `main`.
2. Re-run jobs de `oidc-lab` (rama `oidc-lab`).
3. Esperado: el job no arranca; GitHub lo rechaza por la regla del environment («Branch "oidc-lab" is not allowed to deploy to lab-dev»). No se emite token con `environment:lab-dev`.
4. Para seguir con la prueba B, cambiar la regla a `oidc-lab` (o quitarla).

#### B. Opción E: solo el workflow central (`job_workflow_ref`)

Objetivo: que la identidad solo se obtenga si el token lo pide un workflow reutilizable de `platform-workflows`, no un workflow propio del repo.

1. **Workflow reutilizable** en `platform-workflows`, rama `oidc-lab`, archivo `.github/workflows/oidc-lab-reusable.yml`:

   ```yaml
   name: oidc-lab-reusable

   on:
     workflow_call:

   permissions:
     contents: read

   jobs:
     lab:
       runs-on: ubuntu-24.04
       environment: lab-dev
       permissions:
         contents: read
         id-token: write
       steps:
         - name: Claims OIDC
           run: |
             set -euo pipefail
             T=$(curl -sS -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=api://AzureADTokenExchange" | jq -r .value)
             P=$(cut -d. -f2 <<< "$T" | tr '_-' '/+')
             while (( ${#P} % 4 )); do P+="="; done
             base64 -d <<< "$P" | jq '{sub, repository, environment, job_workflow_ref} + with_entries(select(.key | startswith("repo_property_")))'

         - name: Azure login
           id: login
           continue-on-error: true
           uses: azure/login@a641126d1b8aa4d1fa005f4f92df94a3a4c4c906 # v3.1.0
           with:
             client-id: ${{ secrets.AZURE_CLIENT_ID }}
             tenant-id: ${{ secrets.AZURE_TENANT_ID }}
             subscription-id: ${{ secrets.AZURE_SUBSCRIPTION_ID }}

         - name: Resultado
           env:
             OUTCOME: ${{ steps.login.outcome }}
           run: |
             echo "### Login (reutilizable): $OUTCOME" >> "$GITHUB_STEP_SUMMARY"
   ```

   El environment y sus secrets son los del repo que llama (saveio-android). `platform-workflows` ya permite que otros repos de la organización usen sus workflows reutilizables.

2. **Llamada** desde saveio-android: agregar un segundo job a `oidc-lab.yml` en la rama `oidc-lab`:

   ```yaml
     central:
       permissions:
         contents: read
         id-token: write
       uses: cvch29/platform-workflows/.github/workflows/oidc-lab-reusable.yml@oidc-lab
       secrets: inherit
   ```

3. **Plantilla del repo** con `job_workflow_ref` al final:

   ```bash
   curl -sS -X PUT "${API[@]}" "https://api.github.com/repos/cvch29/app-saveio-android/actions/oidc/customization/sub" \
     -d '{"use_default":false,"include_claim_keys":["repository_owner_id","repo_property_tribu","context","job_workflow_ref"]}'
   ```

4. Push a `oidc-lab` (o Re-run). Anotar el `sub` de los dos jobs:

   | Job | `job_workflow_ref` esperado |
   |---|---|
   | `lab` (workflow propio del repo) | `cvch29/app-saveio-android/.github/workflows/oidc-lab.yml@refs/heads/oidc-lab` |
   | `central` (reutilizable) | `cvch29/platform-workflows/.github/workflows/oidc-lab-reusable.yml@refs/heads/oidc-lab` |

5. **Credencial solo para el reutilizable**, con el `sub` exacto del job `central` (debería terminar en `:job_workflow_ref:cvch29/platform-workflows/.github/workflows/oidc-lab-reusable.yml@refs/heads/oidc-lab`):

   ```bash
   az identity federated-credential create -g rg-oidc-lab --identity-name id-oidc-lab-dev -n canales-lab-dev-central \
     --issuer https://token.actions.githubusercontent.com --audiences api://AzureADTokenExchange \
     --subject "<sub del job central>"
   ```

6. Re-run. Esperado:

   | Job | Login |
   |---|---|
   | `central` | success |
   | `lab` | `AADSTS700213`: su `sub` lleva el workflow del propio repo y ninguna credencial lo acepta (la `canales-lab-dev` de 10.7 ya no coincide porque el `sub` ahora incluye `job_workflow_ref`) |

En el modelo final la credencial apuntaría a `@refs/heads/main` (o a un tag) de los workflows reutilizables de `platform-workflows`, y la referencia que usan los repos (`uses: …@main`) debe coincidir exactamente.

#### C. Revertir

Igual que 10.8: plantilla con `{"use_default":true}`, quitar la regla o borrar `lab-dev`, borrar la rama `oidc-lab` en los dos repos y `rg-oidc-lab`.

#### Resultados de los controles

| Prueba | Resultado |
|---|---|
| A. Environment restringido a `main` rechaza el job de la rama `oidc-lab` | Pendiente |
| B. `sub` del job `central` con `job_workflow_ref` | **Sí** (24-12-2026): el `sub` termina en `:job_workflow_ref:cvch29/platform-workflows/.github/workflows/oidc-lab-reusable.yml@refs/heads/oidc-lab` |
| B. Login OK solo desde el reutilizable | **Sí**: `central / lab` entra con `canales-lab-dev-central` |
| B. Login rechazado desde el workflow propio del repo | **Sí**: `lab` falla con `AADSTS700213` con la misma tribu y el mismo environment |

Conclusión de B: con `job_workflow_ref` en el `sub`, la identidad solo se obtiene desde el workflow central aprobado (repo, archivo y referencia exactos). Un workflow escrito en el repo de la tribu, aunque use el mismo environment, no la obtiene. En el modelo final la referencia sería `@refs/heads/main` o un tag de `platform-workflows`, y los repos deben llamar exactamente a esa referencia.

### 10.12 Más de una custom property en el `sub`

Se pueden incluir varias: cada una se agrega en **Custom property claims** de la organización (o con un `POST` por property) y se lista en `include_claim_keys` en el orden deseado.

Ejemplo con `tribu` y `squad`:

```bash
curl -sS -X POST "${API[@]}" "https://api.github.com/orgs/cvch29/actions/oidc/customization/properties/repo" -d '{"custom_property_name":"squad"}'
curl -sS -X PUT "${API[@]}" "https://api.github.com/repos/cvch29/app-saveio-android/actions/oidc/customization/sub" \
  -d '{"use_default":false,"include_claim_keys":["repository_owner_id","repo_property_tribu","repo_property_squad","context","job_workflow_ref"]}'
```

`sub` esperado (confirmar en el log):

```
repository_owner_id:192062919:repo_property_tribu:canales:repo_property_squad:<squad>:environment:lab-dev:job_workflow_ref:cvch29/platform-workflows/.github/workflows/oidc-lab-reusable.yml@refs/heads/oidc-lab
```

Qué cambia según las properties que se usen:

| Combinación | Una credencial por | Granularidad | Credenciales por identidad |
|---|---|---|---|
| `tribu` | tribu × environment | Toda la tribu comparte acceso | Pocas |
| `tribu` + `squad` | squad × environment | Cada squad, solo lo suyo | Una por squad: con muchos squads vuelve el límite de 20 por identidad, salvo que cada squad tenga su identidad |
| `tribu` + `family` (o `stack`) | tribu × familia × environment | Ej. separar `mobile` de `backend` dentro de una tribu | Intermedio |

Cuidados:

- **El orden de `include_claim_keys` es el orden del `sub`**. Cambiarlo cambia el `sub` y rompe las credenciales.
- **Texto libre vs. lista cerrada**: `tribu` y `squad` son de texto libre; un error de tipeo (`Canales`, `canales `) produce otro `sub` y el login falla. `family`, `stack` y `branching` son listas cerradas y no tienen ese riesgo. Si se usa `squad` en el `sub`, conviene convertirla en lista cerrada o validarla en el self-service.
- **Repo sin valor**: no está documentado qué pasa con el `sub` si el repo no tiene valor en una property incluida (si la clave se omite o queda vacía). Probarlo antes de adoptarlo: un repo sin `squad` podría coincidir con otra credencial o con ninguna.
- **Quién edita las properties**: todas las que formen parte del `sub` deben ser editables solo por la organización.
- **Longitud**: cada property y `job_workflow_ref` alargan el `sub`. Las federated credentials de Entra tienen un límite de longitud del subject: comprobarlo con la combinación final.
- **Nombres de claim**: solo letras, números y guion bajo (`repo_property_<nombre>`). Una property con guion en el nombre no se puede usar en la plantilla.

Guía paso a paso en saveio-android: [10.13](#1013-guía-tribu--squad-en-app-saveio-android).

### 10.13 Guía: `tribu` + `squad` en `app-saveio-android`

Objetivo: que el `sub` incluya la tribu **y** el squad del repo, y que una credencial por squad dé acceso solo a los repos de ese squad, siempre desde el workflow central (`job_workflow_ref`).

Parte del estado de 10.11 B: rama `oidc-lab` en saveio-android (jobs `lab` y `central`) y en platform-workflows (`oidc-lab-reusable.yml`), environment `lab-dev`, identidad `id-oidc-lab-dev` y `tribu` incluida en el token.

Ventana de riesgo: igual que antes, desde el paso 3 hasta el paso 9 no hay merges a `main` ni `release/**` en saveio-android, y se evita el nocturno de las 05:25 UTC.

#### 1. Variables y estado

```bash
export GH_TOKEN=<PAT classic con admin:org y repo; solo en tu terminal>
ORG=cvch29
REPO=app-saveio-android
API=(-H "Authorization: Bearer ${GH_TOKEN}" -H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2026-03-10")
curl -sS "${API[@]}" "https://api.github.com/repos/${ORG}/${REPO}/properties/values" | jq -r '.[] | "\(.property_name)=\(.value)"'
curl -sS "${API[@]}" "https://api.github.com/orgs/${ORG}/actions/oidc/customization/properties/repo"
curl -sS "${API[@]}" "https://api.github.com/repos/${ORG}/${REPO}/actions/oidc/customization/sub"
```

- `squad` debe tener valor en saveio-android. Si está vacía: Organization → Settings → Custom properties → `squad` del repo (o el self-service). Anotar el valor exacto (mayúsculas y espacios incluidos).
- La segunda llamada muestra las properties incluidas en el token (hoy `tribu`).

#### 2. Incluir `squad` en el token

UI: Organization → Settings → Actions → **OIDC** → **Custom property claims** → seleccionar también `squad` → **Save custom property claims**. No tocar la sección «Subject claim» de esa página.

API equivalente:

```bash
curl -sS -X POST "${API[@]}" "https://api.github.com/orgs/${ORG}/actions/oidc/customization/properties/repo" -d '{"custom_property_name":"squad"}'
```

Re-run all jobs de `oidc-lab`: en «Claims OIDC» aparece `"repo_property_squad": "<squad>"`. El `sub` no cambia todavía y el job `central` sigue entrando.

#### 3. Plantilla con `tribu` y `squad`

```bash
curl -sS -X PUT "${API[@]}" "https://api.github.com/repos/${ORG}/${REPO}/actions/oidc/customization/sub" \
  -d '{"use_default":false,"include_claim_keys":["repository_owner_id","repo_property_tribu","repo_property_squad","context","job_workflow_ref"]}'
curl -sS "${API[@]}" "https://api.github.com/repos/${ORG}/${REPO}/actions/oidc/customization/sub"
```

#### 4. Leer el `sub` nuevo

Re-run all jobs. En el job `central / lab`, «Claims OIDC» debería mostrar:

```
repository_owner_id:192062919:repo_property_tribu:canales:repo_property_squad:<squad>:environment:lab-dev:job_workflow_ref:cvch29/platform-workflows/.github/workflows/oidc-lab-reusable.yml@refs/heads/oidc-lab
```

Los dos logins fallan con `AADSTS700213` (esperado: `canales-lab-dev-central` no incluye `squad`). Anotar el `sub` exacto.

#### 5. Credencial por squad

```bash
az identity federated-credential create -g rg-oidc-lab --identity-name id-oidc-lab-dev -n canales-<squad>-lab-dev-central \
  --issuer https://token.actions.githubusercontent.com --audiences api://AzureADTokenExchange \
  --subject "<sub exacto del job central / lab>"
```

El nombre de la credencial solo admite letras, números, guiones y guion bajo: si el squad tiene espacios, usar otra forma en `-n` (el `--subject` va igual que en el log).

Re-run all jobs. Esperado: `central / lab` **success**, `lab` **`AADSTS700213`**.

#### 6. Prueba negativa: otro squad

1. Cambiar temporalmente `squad` de saveio-android a otro valor (ej. `squad-test`).
2. Re-run all jobs: el `sub` muestra `repo_property_squad:squad-test` y `central / lab` falla con `AADSTS700213`.
3. Devolver el valor original → Re-run → `central / lab` success.

Esto demuestra que dos squads de la misma tribu no comparten acceso.

#### 7. Prueba de texto libre

1. Cambiar `squad` a la misma palabra con otra mayúscula o un espacio al final (ej. `<Squad>` o `<squad> `).
2. Re-run: anotar si el `sub` cambia y si el login falla.
3. Devolver el valor original.

Si falla, queda demostrado el riesgo de usar una property de texto libre en el `sub`.

#### 8. Prueba: `squad` vacío

1. Quitar el valor de `squad` en saveio-android.
2. Re-run all jobs: anotar el `sub` de `central / lab` (¿desaparece `repo_property_squad`?, ¿queda `repo_property_squad:` vacío?, ¿falla el job?) y el resultado del login.
3. Devolver el valor original → Re-run → success.

Este comportamiento no está documentado por GitHub y es necesario conocerlo antes de adoptar `squad` en el `sub`: un repo sin squad no debería coincidir con ninguna credencial.

#### 9. Revertir

```bash
curl -sS -X PUT "${API[@]}" "https://api.github.com/repos/${ORG}/${REPO}/actions/oidc/customization/sub" -d '{"use_default":true}'
curl -sS "${API[@]}" "https://api.github.com/repos/${ORG}/${REPO}/actions/oidc/customization/sub"
```

Re-run: el `sub` vuelve a `repo:cvch29@192062919/app-saveio-android@1505044631:environment:lab-dev` (job `lab`) y el repo queda como estaba. La inclusión de `squad` en el token puede quedar; para quitarla:

```bash
curl -sS -X DELETE "${API[@]}" "https://api.github.com/orgs/${ORG}/actions/oidc/customization/properties/repo/squad"
```

#### 10. Resultados

| Prueba | Resultado |
|---|---|
| `repo_property_squad` aparece en el token (paso 2) | **Sí** (24-12-2026) |
| `sub` exacto con `tribu` + `squad` (paso 4) | **Sí**: `repository_owner_id:192062919:repo_property_tribu:canales:repo_property_squad:<squad>:environment:lab-dev:job_workflow_ref:cvch29/platform-workflows/.github/workflows/oidc-lab-reusable.yml@refs/heads/oidc-lab` |
| Login OK con la credencial por squad desde `central` (paso 5) | **Sí** |
| Login rechazado desde el workflow propio (`lab`) (paso 5) | **Sí** (`AADSTS700213`) |
| Otro squad rechazado (paso 6) | Pendiente |
| Mayúscula o espacio cambian el `sub` (paso 7) | Pendiente |
| `sub` y login con `squad` vacío (paso 8) | Pendiente |
| Repo vuelve al estado original (paso 9) | Pendiente |
