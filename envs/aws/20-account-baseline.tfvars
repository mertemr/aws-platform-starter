github_repository = "example-org/aws-platform-starter"
# Set the IDs when the repository uses immutable OIDC subjects, or every role refuses its tokens:
#   gh api repos/<owner>/<repo>/actions/oidc/customization/sub    # use_immutable_subject
#   gh api repos/<owner>/<repo> --jq '.owner.id, .id'
# github_repository_ids = { owner = "123456", repository = "7890123" }
budget_emails = ["finops@example.com"]
