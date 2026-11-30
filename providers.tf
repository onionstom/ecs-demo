provider "aws" {
  region = var.region

  # Every resource gets these tags - makes the demo easy to find (and clean up) in the console.
  default_tags {
    tags = {
      Project   = var.name
      ManagedBy = "terraform"
      Repo      = "onionstom/ecs-demo"
    }
  }
}
