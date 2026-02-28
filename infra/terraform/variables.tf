variable "cluster_name" {
  description = "Nombre del cluster (igual a tu variable CLUSTER)"
  type        = string
  default     = "finlab"
}

variable "namespace" {
  description = "Namespace de Kubernetes (igual a tu variable NAMESPACE)"
  type        = string
  default     = "finlab"
}

variable "image_tag" {
  description = "Tag de las imágenes (igual a tu variable TAG)"
  type        = string
  default     = "1.0.0"
}

variable "internal_registry" {
  description = "Registro interno para que K3d vea las imágenes"
  type        = string
  default     = "finlab-registry:5000"
}

# Puerto del registro externo (localhost) para la creación del cluster
variable "registry_port" {
  type    = string
  default = "5001"
}

variable "registry_name" {
  description = "Nombre del registro de k3d"
  type        = string
  default     = "finlab-registry" # Este es el nombre que usamos en el script de bash
}

