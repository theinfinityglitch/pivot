const zlua = @import("zlua");
const Lua = zlua.Lua;
const Config = @import("../config.zig").Config;

const config_key = "pivot.config";

pub fn setConfig(lua: *Lua, config: *Config) void {
    lua.pushLightUserdata(config);
    lua.setField(zlua.registry_index, config_key);
}

pub fn getConfig(lua: *Lua) *Config {
    _ = lua.getField(zlua.registry_index, config_key);
    defer lua.pop(1);
    return lua.toUserdata(Config, -1) catch unreachable;
}
