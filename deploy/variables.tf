variable "admin_password" {
  description = "Project Zomboid server admin password"
  type        = string
  sensitive   = true
}

variable "workshop_collection_id" {
  description = "Steam Workshop collection ID to install mods from (empty string = no mods)"
  type        = string
  default     = ""
}
