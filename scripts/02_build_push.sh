#!/usr/bin/env bash
set -euo pipefail

# Colores para la terminal
ok()   { echo -e "\e[32mOK:\e[0m $*"; }
fail() { echo -e "\e[31mERROR:\e[0m $*" >&2; exit 1; }

# 1. Parámetros de configuración
NAMESPACE="finlab"
HOST_REG="localhost:5001"           # Registro para empujar desde WSL
TAG="${TAG:-1.0.0}"                 # Versión de tus microservicios PCEL

echo "== Iniciando Build & Push para PCEL =="
echo "Registro: $HOST_REG"
echo "Tag:      $TAG"
echo

# 2. Validación de directorios
# Asegúrate de que las rutas coincidan con tu estructura en apps/
[ -d "./apps/backend" ]     || fail "No existe ./apps/backend"
[ -d "./apps/pcel-search" ] || fail "No existe ./apps/pcel-search"
[ -d "./apps/pcel-cart" ]   || fail "No existe ./pcel-cart"

# 3. Construcción de Imágenes (Docker Build)
echo "== Construyendo imágenes de Docker =="
docker build -t "${HOST_REG}/${NAMESPACE}/backend:${TAG}" ./apps/backend
docker build -t "${HOST_REG}/${NAMESPACE}/pcel-search:${TAG}" ./apps/pcel-search
docker build -t "${HOST_REG}/${NAMESPACE}/pcel-cart:${TAG}" ./apps/pcel-cart
ok "Imágenes construidas exitosamente"

# 4. Publicación en el Registro (Docker Push)
echo "== Subiendo imágenes al registro local =="
docker push "${HOST_REG}/${NAMESPACE}/backend:${TAG}"
docker push "${HOST_REG}/${NAMESPACE}/pcel-search:${TAG}"
docker push "${HOST_REG}/${NAMESPACE}/pcel-cart:${TAG}"
ok "Todas las imágenes publicadas en ${HOST_REG}"

echo
echo "== PASO SIGUIENTE =="
echo "Ahora puedes ejecutar: terraform apply"
