locals {
  name_component = upper(replace(var.project_name, "-", ""))

  resource_group_name = coalesce(var.resource_group_name, "VSEDHRRG${local.name_component}001")
  budget_name         = coalesce(var.budget_name, "VSEDHRBUD${local.name_component}001")
}