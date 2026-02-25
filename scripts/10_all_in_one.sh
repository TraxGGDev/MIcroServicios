#!/usr/bin/env bash
set -euo pipefail

fail() { echo "ERROR: $*" >&2; exit 1; }
warn() { echo "WARN: $*" >&2; }
ok()   { echo "OK: $*"; }

# Parámetros (Finlab standard)
CLUSTER="finlab"
NAMESPACE="finlab"
HOST_REG="localhost:5001"                 # push target desde WSL
K3D_REG_NAME="finlab-registry"
INTERNAL_REG="${K3D_REG_NAME}:5000"       # pull target desde nodos k3d
TAG="${TAG:-1.0.0}"                       # Cambié a 1.0.0 para tus microservicios

echo "== Finlab: full lab run with PCEL Microservices =="
echo "Cluster:      $CLUSTER"
echo "Namespace:    $NAMESPACE"
echo "Tag:          $TAG"
echo

# 0) Validación previa
if [ -x "./scripts/06_validate_env.sh" ]; then
    bash ./scripts/06_validate_env.sh
fi

docker ps >/dev/null 2>&1 || fail "Docker no accesible."

# 1) Reset cluster
k3d cluster delete "$CLUSTER" >/dev/null 2>&1 || true

# 2) Create cluster (k3d)
k3d cluster create "$CLUSTER" \
  --agents 2 \
  --registry-create "${K3D_REG_NAME}:0.0.0.0:5001"

kubectl create ns "$NAMESPACE" >/dev/null 2>&1 || true
ok "Cluster creado"

# 3) Build & push images
echo "== Building Backend, Frontend AND PCEL Services =="
# Validamos carpetas
[ -d "./apps/backend" ] || fail "No existe ./apps/backend"
[ -d "./apps/pcel-search" ] || fail "No existe ./pcel-search"
[ -d "./apps/pcel-cart" ] || fail "No existe ./pcel-cart"

# Build Originales
docker build -t "${HOST_REG}/${NAMESPACE}/backend:${TAG}" ./apps/backend
docker build -t "${HOST_REG}/${NAMESPACE}/frontend:${TAG}" ./apps/frontend

# Build PCEL (Tus nuevos microservicios)
docker build -t "${HOST_REG}/${NAMESPACE}/pcel-search:${TAG}" ./apps/pcel-search
docker build -t "${HOST_REG}/${NAMESPACE}/pcel-cart:${TAG}" ./apps/pcel-cart

# Push de todo
docker push "${HOST_REG}/${NAMESPACE}/backend:${TAG}"
docker push "${HOST_REG}/${NAMESPACE}/frontend:${TAG}"
docker push "${HOST_REG}/${NAMESPACE}/pcel-search:${TAG}"
docker push "${HOST_REG}/${NAMESPACE}/pcel-cart:${TAG}"
ok "Todas las imágenes publicadas"

# 4) Deploy with Helm
echo "== Deploy via Helm (including Search and Cart) =="
helm upgrade --install finlab ./infra/helm/finlab -n "$NAMESPACE" --create-namespace \
  --set registry="$INTERNAL_REG" \
  --set backend.image="${NAMESPACE}/backend" \
  --set backend.tag="$TAG" \
  --set frontend.image="${NAMESPACE}/frontend" \
  --set frontend.tag="$TAG" \
  --set search.image="${NAMESPACE}/pcel-search" \
  --set search.tag="$TAG" \
  --set cart.image="${NAMESPACE}/pcel-cart" \
  --set cart.tag="$TAG"

echo "== Wait rollout for all services =="
kubectl -n "$NAMESPACE" rollout status deploy/backend --timeout=120s
kubectl -n "$NAMESPACE" rollout status deploy/frontend --timeout=120s
kubectl -n "$NAMESPACE" rollout status deploy/search --timeout=120s
kubectl -n "$NAMESPACE" rollout status deploy/cart --timeout=120s

ok "Despliegue completo y saludable"

echo "== Current state =="
kubectl -n "$NAMESPACE" get deploy,svc,pods -o wide