const zlua = @import("zlua");
const Lua = zlua.Lua;
const option_readers = @import("option_readers.zig");
const error_handling = @import("error_handling.zig");
const Diag = error_handling.Diag;
const Config = @import("../config.zig").Config;
const state = @import("state.zig");

pub fn register(lua: *Lua) void {
    lua.pushFunction(zlua.wrap(pivotWindow));
    lua.setField(-2, "window");
}

fn pivotWindow(lua: *Lua) i32 {
    var diag: Diag = .{};
    return pivotWindowImpl(lua, &diag) catch error_handling.raise(lua, &diag);
}

fn pivotWindowImpl(lua: *Lua, diag: *Diag) error{Invalid}!i32 {
    const config = state.getConfig(lua);
    const parsed = try parsePanelOptions(lua, 1, config.panel, diag);

    config.panel = parsed;
    return 0;
}

fn parsePanelOptions(lua: *Lua, table_index: i32, current: Config.Panel, diag: *Diag) error{Invalid}!Config.Panel {
    var panel_options = current;
    const ctx = "pivot.window";

    if (try option_readers.optString(lua, table_index, "namespace", ctx, diag)) |value| panel_options.namespace = value;
    if (try option_readers.optInt(lua, table_index, "width", 0, 65535, ctx, diag)) |value| panel_options.width = @intCast(value);
    if (try option_readers.optInt(lua, table_index, "height", 0, 65535, ctx, diag)) |value| panel_options.height = @intCast(value);

    return panel_options;
}
