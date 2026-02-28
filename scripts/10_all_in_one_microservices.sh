#!/usr/bin/env bash
set -euo pipefail

fail() { echo "ERROR: $*" >&2; exit 1; }
warn() { echo "WARN: $*" >&2; }
ok() { echo "OK: $*"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

CLUSTER="${CLUSTER:-finlab}"
NAMESPACE="${NAMESPACE:-finlab}"
RELEASE="${RELEASE:-finlab}"
HOST_REG="${HOST_REG:-localhost:5001}"       # Push target from host
K3D_REG_NAME="${K3D_REG_NAME:-finlab-registry}"
INTERNAL_REG="${INTERNAL_REG:-${K3D_REG_NAME}:5000}" # Pull target from k3d nodes
TAG="${TAG:-0.1.0}"

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || fail "Falta herramienta: $1"
}

minimal_validate() {
  echo "== Finlab: validación mínima de entorno =="
  [ -d "./apps" ] || fail "No existe ./apps. Ejecuta desde la raíz del repo."
  [ -d "./infra/helm/finlab" ] || fail "No existe ./infra/helm/finlab."
  need_cmd docker
  need_cmd kubectl
  need_cmd helm
  need_cmd k3d
  docker ps >/dev/null 2>&1 || fail "Docker no accesible sin sudo. Ejecuta ./scripts/07_fix_permissions.sh"
  ok "Validación mínima completada"
}

diagnose_rollout_failure() {
  local app_label="$1"
  local describe_out
  describe_out="$(mktemp)"

  echo
  echo "== Diagnóstico de rollout (app=${app_label}) =="
  kubectl -n "${NAMESPACE}" get pods -o wide || true
  kubectl -n "${NAMESPACE}" get events --sort-by=.lastTimestamp | tail -n 60 || true

  kubectl -n "${NAMESPACE}" describe pod -l "app=${app_label}" >"${describe_out}" 2>&1 || true
  cat "${describe_out}" || true

  echo
  echo "== Filtro (Image/Failed/Pull/Back-off/Err/Mount/PVC/Warning) =="
  grep -Ei "Image:|Failed|pull|Back-off|Err|Mount|PVC|Warning" "${describe_out}" || true
  rm -f "${describe_out}"
}

wait_rollout() {
  local deploy_name="$1"
  local timeout_seconds="$2"

  echo
  echo "== Wait rollout: deploy/${deploy_name} (timeout ${timeout_seconds}s) =="
  if ! kubectl -n "${NAMESPACE}" rollout status "deploy/${deploy_name}" --timeout="${timeout_seconds}s"; then
    echo "Rollout deploy/${deploy_name} falló."
    diagnose_rollout_failure "${deploy_name}"
    exit 60
  fi
}

echo "== Finlab: full lab run (microservices) =="
echo "Cluster:      ${CLUSTER}"
echo "Namespace:    ${NAMESPACE}"
echo "Host registry (push):     ${HOST_REG}"
echo "Internal registry (pull): ${INTERNAL_REG}"
echo "Tag:          ${TAG}"
echo

# 0) Validación previa (reusar script oficial si está disponible)
if [ -x "./scripts/06_validate_env.sh" ]; then
  bash ./scripts/06_validate_env.sh
else
  warn "No existe ./scripts/06_validate_env.sh o no es ejecutable. Se realizará validación mínima."
  minimal_validate
fi

# Hard requirement: docker daemon sin sudo
docker ps >/dev/null 2>&1 || fail "Docker no accesible sin sudo. Ejecuta ./scripts/07_fix_permissions.sh"

# 1) Reset cluster y registro asociado
echo
echo "== Reset cluster =="
k3d cluster delete "${CLUSTER}" >/dev/null 2>&1 || true
k3d registry delete "${K3D_REG_NAME}" >/dev/null 2>&1 || true

# 2) Create cluster + registry
echo
echo "== Create cluster (k3d) =="
k3d cluster create "${CLUSTER}" \
  --agents 2 \
  --registry-create "${K3D_REG_NAME}:0.0.0.0:5001"

kubectl create ns "${NAMESPACE}" >/dev/null 2>&1 || true
ok "Cluster creado"

# 3) Build & push images (host registry)
echo
echo "== Build & push images to host registry =="

BUILD_TARGETS=(
  "gateway|apps/gateway|finlab/gateway"
  "products-service|apps/products-service|finlab/products-service"
  "cart-service|apps/cart-service|finlab/cart-service"
  "orders-service|apps/orders-service|finlab/orders-service"
  "frontend|apps/frontend|finlab/frontend"
)

for target in "${BUILD_TARGETS[@]}"; do
  IFS="|" read -r service_name service_path image_repo <<< "${target}"
  [ -d "./${service_path}" ] || fail "No existe ./${service_path}. Ejecuta desde la raíz del repo."
  echo "== Build ${service_name} =="
  docker build -t "${HOST_REG}/${image_repo}:${TAG}" "./${service_path}"
done

for target in "${BUILD_TARGETS[@]}"; do
  IFS="|" read -r service_name _ image_repo <<< "${target}"
  echo "== Push ${service_name} =="
  docker push "${HOST_REG}/${image_repo}:${TAG}"
done
ok "Imágenes publicadas en ${HOST_REG}"

# 3.1) DNS + reachability checks desde nodo k3d
echo
echo "== DNS/Reachability check (inside k3d node) =="
K3D_NODE="k3d-${CLUSTER}-server-0"
docker exec "${K3D_NODE}" sh -c "nslookup ${K3D_REG_NAME}" \
  || fail "El nodo no puede resolver '${K3D_REG_NAME}'. Pull fallará."
docker exec "${K3D_NODE}" sh -c "wget -qO- http://${K3D_REG_NAME}:5000/v2/" >/dev/null \
  || fail "El nodo no puede acceder a http://${K3D_REG_NAME}:5000/v2/. Pull fallará."
ok "Registry accesible dentro del cluster"

# 4) Deploy via Helm (forzar internal registry + tags por servicio)
echo
echo "== Deploy via Helm (microservices) =="
helm upgrade --install "${RELEASE}" ./infra/helm/finlab -n "${NAMESPACE}" --create-namespace \
  --set registry="${INTERNAL_REG}" \
  --set gateway.image="finlab/gateway" \
  --set gateway.tag="${TAG}" \
  --set products.image="finlab/products-service" \
  --set products.tag="${TAG}" \
  --set cart.image="finlab/cart-service" \
  --set cart.tag="${TAG}" \
  --set orders.image="finlab/orders-service" \
  --set orders.tag="${TAG}" \
  --set frontend.image="finlab/frontend" \
  --set frontend.tag="${TAG}"

# 5) Wait rollouts reales del chart
wait_rollout postgres 420
wait_rollout gateway 300
wait_rollout products 300
wait_rollout cart 300
wait_rollout orders 300
wait_rollout frontend 300

echo
echo "== Current state =="
kubectl -n "${NAMESPACE}" get deploy,svc,pods -o wide

# 6) Self-healing check
echo
echo "== Self-healing check: delete one gateway pod =="
GATEWAY_POD="$(kubectl -n "${NAMESPACE}" get pod -l app=gateway -o jsonpath='{.items[0].metadata.name}')"
[ -n "${GATEWAY_POD}" ] || fail "No se encontró pod de gateway para la prueba de self-healing."
kubectl -n "${NAMESPACE}" delete pod "${GATEWAY_POD}" --wait=false >/dev/null
wait_rollout gateway 300
ok "Self-healing validado"

echo
echo "== Done =="
echo "UI local:"
echo "  kubectl -n ${NAMESPACE} port-forward svc/frontend 8080:80"
