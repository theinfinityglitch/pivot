const std = @import("std");
const log = std.log.scoped(.host);

const Lua = @import("zlua").Lua;

pub const Host = struct {
    lua: *Lua,

    pub fn init(allocator: std.mem.Allocator) !Host {
        const lua = try Lua.init(allocator);
        errdefer lua.deinit();
        lua.openLibs();
        return .{ .lua = lua };
    }

    pub fn deinit(self: *Host) void {
        self.lua.deinit();
    }

    pub fn runFile(self: *Host, path: [:0]const u8) !void {
        try self.lua.loadFile(path);
        try self.lua.protectedCall(.{});
    }
};
