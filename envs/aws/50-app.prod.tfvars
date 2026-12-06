environment   = "prod"
hostname      = "example-app.example.com"
desired_count = 4
capacity      = { on_demand_base = 2 }
autoscaling   = { min_capacity = 4, max_capacity = 12, memory_target = 70 }
