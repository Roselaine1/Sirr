-- luacheck: unused variables and functions, unreachable code. WoW's API is all globals, so globals aren't checked.
-- luacheck finds unused variables and functions, unreachable code and the like.
-- WoW's API is all globals, so globals aren't checked.
std = "lua51"
allow_defined = true
global = false
unused_args = false
max_line_length = false
ignore = { "42", "43", "213", "542", "611", "612", "613", "614" } -- shadowing, unused loop vars, empty ifs, whitespace
exclude_files = { "tools/**", "tests/**" }
