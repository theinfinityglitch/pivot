const Lua = @import("zlua").Lua;
const Config = @import("../config.zig").Config;

const state = @import("state.zig");
const log_api = @import("log.zig");
const window_api = @import("window.zig");

/// Registers the public `pivot` table and stores the config for API functions.
pub fn register(lua: *Lua, config: *Config) void {
    state.setConfig(lua, config);

    lua.newTable();
    log_api.register(lua);
    window_api.register(lua);
    lua.setGlobal("pivot");
}
