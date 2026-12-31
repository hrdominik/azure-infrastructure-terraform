locals {
  # Derived resource names belong here; deployment inputs and optional overrides belong in variables.tf.
  name_prefix    = upper(replace(var.name_prefix, "-", ""))
  name_component = upper(replace(var.name_component, "-", ""))

  resource_group_name = coalesce(var.resource_group_name, "${local.name_prefix}RG${local.name_component}001")
  acr_name            = coalesce(var.acr_name, lower("${local.name_prefix}ACR${local.name_component}001"))
  budget_name         = "${local.name_prefix}BUD${local.name_component}001"
}
