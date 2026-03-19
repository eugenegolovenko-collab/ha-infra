# snapshots.tf

resource "aws_dlm_lifecycle_policy" "ha_infra_snapshots" {
  description        = "Daily snapshots for ha-infra instances, 7 day retention"
  execution_role_arn = aws_iam_role.dlm_role.arn
  state              = "ENABLED"

  policy_details {
    resource_types = ["VOLUME"]

    # Applies to all project instances with the tag Project = ha-infra
    target_tags = {
      Project = "ha-infra"
    }

    schedule {
      name = "daily-7day-retention"

      create_rule {
        interval      = 24
        interval_unit = "HOURS"
        times         = ["03:00"] # UTC
      }

      retain_rule {
        count = 7 # keep the last 7 snapshots
      }

      # Tag created snapshots
      tags_to_add = {
        SnapshotCreator = "DLM"
        Project         = "ha-infra"
      }

      copy_tags = true
    }
  }

  tags = {
    Name    = "ha-infra-dlm-policy"
    Project = "ha-infra"
  }
}
