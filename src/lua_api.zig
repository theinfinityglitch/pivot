const std = @import("std");
const log = std.log.scoped(.lua_api);

const zlua = @import("zlua");
const Lua = zlua.Lua;
const Config = @import("config.zig").Config;

const config_key = "pivot.config";

pub fn register(lua: *Lua, config: *Config) void {
    lua.pushLightUserdata(config);
    lua.setField(zlua.registry_index, config_key);

    lua.newTable();
    lua.pushFunction(zlua.wrap(pivotLog));
    lua.setField(-2, "log");
    lua.setGlobal("pivot");
}

fn getConfig(lua: *Lua) *Config {
    _ = lua.getField(zlua.registry_index, config_key);
    defer lua.pop(1);
    return lua.toUserdata(Config, -1) catch unreachable;
}

/// Test function to log via API.
fn pivotLog(lua: *Lua) i32 {
    const message = lua.checkString(1);
    std.log.scoped(.script).info("{s}", .{message});
    return 0;
}

// fn pivotWindow(lua: *Lua) i32 {
//     const tree = getConfig(lua);
// }
