locals {
  # Derived resource names belong here; deployment inputs and optional overrides belong in variables.tf.
  name_component = upper(replace(var.name_component, "-", ""))

  resource_group_name = coalesce(var.resource_group_name, "VSEDHRRG${local.name_component}001")
  acr_name            = coalesce(var.acr_name, lower("VSEDHRACR${local.name_component}001"))
  budget_name         = "VSEDHRBUD${local.name_component}001"
}
