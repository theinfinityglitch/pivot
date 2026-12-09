const std = @import("std");

const zlua = @import("zlua");
const Lua = zlua.Lua;
const option_readers = @import("option_readers.zig");
const error_handling = @import("error_handling.zig");
const Diag = error_handling.Diag;
const Config = @import("../config.zig").Config;

const config_key = "pivot.config";

pub fn register(lua: *Lua, config: *Config) void {
    std.log.info("height {}", .{config.panel.height});
    lua.pushLightUserdata(config);
    lua.setField(zlua.registry_index, config_key);

    lua.newTable();
    lua.pushFunction(zlua.wrap(pivotLog));
    lua.setField(-2, "log");
    lua.pushFunction(zlua.wrap(pivotWindow));
    lua.setField(-2, "window");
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

fn pivotWindow(lua: *Lua) i32 {
    var diag: Diag = .{};
    return pivotWindowImpl(lua, &diag) catch error_handling.raise(lua, &diag);
}

fn pivotWindowImpl(lua: *Lua, diag: *Diag) error{Invalid}!i32 {
    const config = getConfig(lua);
    const parsed = try parsePanelOptions(lua, 1, config.panel, diag);

    config.panel = parsed;
    return 0;
}

fn parsePanelOptions(lua: *Lua, table_index: i32, current: Config.Panel, diag: *Diag) error{Invalid}!Config.Panel {
    var panel_options = current;
    const ctx = "pivot.window";

    std.log.info("height {}", .{panel_options.height});

    if (try option_readers.optString(lua, table_index, "namespace", ctx, diag)) |value| panel_options.namespace = value;
    if (try option_readers.optInt(lua, table_index, "width", 0, 65535, ctx, diag)) |value| panel_options.width = @intCast(value);
    if (try option_readers.optInt(lua, table_index, "height", 0, 65535, ctx, diag)) |value| panel_options.height = @intCast(value);

    std.log.info("height {}", .{panel_options.height});

    return panel_options;
}
