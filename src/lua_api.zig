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

/// A fixed buffer holding the message of the error being raised.
const Diag = struct {
    buf: [255:0]u8 = undefined,

    fn fail(self: *Diag, comptime fmt: []const u8, args: anytype) error{Invalid} {
        const out = std.fmt.bufPrint(self.buf[0..], fmt, args) catch self.buf[0..];
        self.buf[out.len] = 0;
        return error.Invalid;
    }

    fn cstr(self: *const Diag) [*:0]const u8 {
        return &self.buf;
    }
};

/// Raises the Lua error described by `diag`.
fn raise(lua: *Lua, diag: *const Diag) noreturn {
    lua.raiseErrorStr("%s", .{diag.cstr()});
}

fn pivotWindow(lua: *Lua) i32 {
    var diag: Diag = .{};
    return pivotWindowImpl(lua, &diag) catch raise(lua, &diag);
}

fn pivotWindowImpl(lua: *Lua, diag: *Diag) error{Invalid}!i32 {
    const config = getConfig(lua);
    const parsed = try parsePanelOptions(lua, 1, diag);

    config.panel = parsed;
    return 1;
}

fn parsePanelOptions(lua: *Lua, table_index: i32, diag: *Diag) error{Invalid}!Config.Panel {
    var panel_options: Config.Panel = .{};
    const ctx = "pivot.window";

    if (try optString(lua, table_index, "namespace", ctx, diag)) |value| panel_options.namespace = value;
    if (try optInt(lua, table_index, "width", 0, 65535, ctx, diag)) |value| panel_options.width = @intCast(value);
    if (try optInt(lua, table_index, "height", 0, 65535, ctx, diag)) |value| panel_options.height = @intCast(value);

    return panel_options;
}

fn optString(lua: *Lua, table_index: i32, comptime name: [:0]const u8, ctx: []const u8, diag: *Diag) error{Invalid}!?[:0]const u8 {
    const field = lua.getField(table_index, name);
    defer lua.pop(1);
    switch (field) {
        .nil => return null,
        .string => return lua.toString(-1) catch unreachable,
        else => return diag.fail("{s}: '{s}' must be a string, got {s}", .{ ctx, name, lua.typeName(field) }),
    }
}

fn optInt(lua: *Lua, table_index: i32, comptime name: [:0]const u8, min: i64, max: i64, ctx: []const u8, diag: *Diag) error{Invalid}!?i64 {
    const field = lua.getField(table_index, name);
    defer lua.pop(1);
    switch (field) {
        .nil => return null,
        .number => {},
        else => return diag.fail("{s}: '{s}' must be an integer, got {s}", .{ ctx, name, lua.typeName(field) }),
    }
    const value = lua.toInteger(-1) catch {
        return diag.fail("{s}: '{s}' must be a whole number", .{ ctx, name });
    };
    if (value < min or value > max) {
        return diag.fail("{s}: '{s}' must be between {d} and {d}, got {d}", .{ ctx, name, min, max, value });
    }
    return value;
}
