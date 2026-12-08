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
}

fn parsePanelOptions(lua: *Lua, table_index: i32, diag: *Diag) error{Invalid}!Config.Panel {}
