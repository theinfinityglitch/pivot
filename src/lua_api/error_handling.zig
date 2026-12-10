const std = @import("std");

const Lua = @import("zlua").Lua;

/// Per-call state shared by API implementation and option parsing helpers.
pub const Context = struct {
    lua: *Lua,
    name: []const u8,
    message: [255:0]u8 = undefined,

    pub fn init(lua: *Lua, name: []const u8) Context {
        return .{ .lua = lua, .name = name };
    }

    pub fn fail(self: *Context, comptime fmt: []const u8, args: anytype) error{Invalid} {
        const out = std.fmt.bufPrint(self.message[0..], "{s}: " ++ fmt, .{self.name} ++ args) catch self.message[0..];
        self.message[out.len] = 0;
        return error.Invalid;
    }

    pub fn raise(self: *const Context) noreturn {
        self.lua.raiseErrorStr("%s", .{&self.message});
    }
};
