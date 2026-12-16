--!strict
-- Server-only hidden costs for the test zone (phase 2 decision 14). No requires, so Lune can
-- load it by relative path. A surprise is revealed when its target surface is replaced.
-- Clients never see this table; the snapshot lists revealed surprises only.

return { { id = "mold", target = "wall_K_W", cost = 1500 } }
