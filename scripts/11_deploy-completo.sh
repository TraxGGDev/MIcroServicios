#!/usr/bin/env bash
# 'set -e' detiene el script si un comando falla para evitar errores en cadena.
set -e

echo "=== INICIO DEL DESPLIEGUE AUTOMATIZADO FINLAB ==="

# 1. FASE DE INFRAESTRUCTURA (Crear Cluster y Registro)
# Aquí Terraform crea el registro en localhost:5001.
echo "🏗️  Paso 1: Levantando Infraestructura (Cluster + Registry)..."
cd infra/terraform
terraform init
# Ejecutamos solo la creación del cluster y registro.
terraform apply -target=null_resource.cluster_setup -auto-approve

# 2. FASE DE ARTEFACTOS (Construir y Subir)
# Ahora que el puerto 5001 está abierto, llenamos el registro.
echo "🐳 Paso 2: Construyendo y Subiendo imágenes (Tag 1.0.0)..."
cd ../../

# Definimos variables para asegurar consistencia con lo que Terraform espera.
TAG="1.0.0"
HOST_REG="localhost:5001"
NAMESPACE="finlab"

# Construimos y subimos cada microservicio.
# Usamos un bucle para que el código sea limpio y profesional.
for app in backend frontend pcel-search pcel-cart; do
  echo "--- Procesando $app ---"
  # Construcción local
  docker build -t "${HOST_REG}/${NAMESPACE}/${app}:${TAG}" "./apps/${app}"
  # Subida al registro local del cluster
  docker push "${HOST_REG}/${NAMESPACE}/${app}:${TAG}"
done

# 3. FASE DE DESPLIEGUE (Instalar Apps con Helm vía Terraform)
echo "🚀 Paso 3: Desplegando Aplicaciones con Helm..."
cd infra/terraform
# Terraform ahora inyectará los valores de 'registry' y 'tag' automáticamente.
terraform apply -auto-approve

# 4. LIMPIEZA FINAL Y VERIFICACIÓN
echo "🧹 Paso 4: Verificando estado de los Pods..."
# Forzamos un reinicio rápido de los pods de frontend para asegurar que tomen la imagen nueva.
kubectl delete pods -n finlab -l app=frontend --ignore-not-found=true

echo "✅ ¡Todo listo! Tu entorno Finlab está corriendo."
echo "Monitorea tus pods con: kubectl get pods -n finlab -w"