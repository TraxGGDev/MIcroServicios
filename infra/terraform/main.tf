resource "null_resource" "cluster_setup" {
  provisioner "local-exec" {
    # Aquí SÍ puedes usar las variables porque ya las declaramos arriba
    command = "k3d cluster delete ${var.cluster_name} || true && k3d registry delete ${var.registry_name} || true && k3d cluster create ${var.cluster_name} --agents 2 --registry-create ${var.registry_name}:0.0.0.0:${var.registry_port} --wait && k3d kubeconfig merge ${var.cluster_name} --kubeconfig-switch-context"
  }

  provisioner "local-exec" {
    when    = destroy
    # Nombres directos para cumplir con la regla de Terraform
    command = "k3d cluster delete finlab && k3d registry delete finlab-registry"
  }
}
# --- FASE 2: KUBERNETES (Creación del Namespace) ---
resource "kubernetes_namespace" "finlab_ns" {
  metadata {
    name = var.namespace
  }

  # Esperamos a que el cluster esté creado y listo
  depends_on = [null_resource.cluster_setup]
}

# --- FASE 3: APLICACIÓN (Helm Release) ---
resource "helm_release" "finlab_app" {
  name       = "finlab"
  chart      = "../../infra/helm/finlab"
  namespace  = kubernetes_namespace.finlab_ns.metadata[0].name
  wait       = true
  timeout    = 300

  # Forzamos los valores correctos que vimos en el debug manual
  set {
    name  = "registry"
    value = var.internal_registry
  }

  set {
    name  = "frontend.tag"
    value = var.image_tag
  }

  set {
    name  = "backend.tag"
    value = var.image_tag
  }

  set {
    name  = "search.tag"
    value = var.image_tag
  }

  set {
    name  = "cart.tag"
    value = var.image_tag
  }

  depends_on = [kubernetes_namespace.finlab_ns]
}