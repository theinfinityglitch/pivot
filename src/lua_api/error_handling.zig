const std = @import("std");

const Lua = @import("zlua").Lua;

/// A fixed buffer holding the message of the error being raised.
pub const Diag = struct {
    buf: [255:0]u8 = undefined,

    pub fn fail(self: *Diag, comptime fmt: []const u8, args: anytype) error{Invalid} {
        const out = std.fmt.bufPrint(self.buf[0..], fmt, args) catch self.buf[0..];
        self.buf[out.len] = 0;
        return error.Invalid;
    }

    pub fn cstr(self: *const Diag) [*:0]const u8 {
        return &self.buf;
    }
};

/// Raises the Lua error described by `diag`.
pub fn raise(lua: *Lua, diag: *const Diag) noreturn {
    lua.raiseErrorStr("%s", .{diag.cstr()});
}
