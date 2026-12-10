const zlua = @import("zlua");
const Lua = zlua.Lua;
const option_readers = @import("option_readers.zig");
const Context = @import("error_handling.zig").Context;
const Panel = @import("../config.zig").Config.Panel;
const state = @import("state.zig");

pub fn register(lua: *Lua) void {
    lua.pushFunction(zlua.wrap(pivotWindow));
    lua.setField(-2, "window");
}

fn pivotWindow(lua: *Lua) i32 {
    var ctx = Context.init(lua, "pivot.window");
    return pivotWindowImpl(&ctx) catch ctx.raise();
}

fn pivotWindowImpl(ctx: *Context) error{Invalid}!i32 {
    const config = state.getConfig(ctx.lua);
    const parsed = try parsePanelOptions(ctx, 1, config.panel);

    config.updatePanel(parsed) catch {
        return ctx.fail("{s}: out of memory while storing namespace", .{ctx.name});
    };
    return 0;
}

fn parsePanelOptions(ctx: *Context, table_index: i32, current: Panel) error{Invalid}!Panel {
    var panel_options = current;

    if (try option_readers.optString(ctx, table_index, "namespace")) |value| panel_options.namespace = value;
    if (try option_readers.optInt(ctx, table_index, "width", 0, 65535)) |value| panel_options.width = @intCast(value);
    if (try option_readers.optInt(ctx, table_index, "height", 0, 65535)) |value| panel_options.height = @intCast(value);

    return panel_options;
}
