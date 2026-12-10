const std = @import("std");
const log = std.log.scoped(.host);

const zlua = @import("zlua");
const Lua = zlua.Lua;
const api = @import("lua_api/api.zig");
const Config = @import("config.zig").Config;

pub const Error = error{
    /// The file doesn't exist or can't be read.
    ConfigNotReadable,
    /// The file has a syntax error.
    ConfigSyntax,
    /// The script raised an error while running.
    ConfigRuntime,
    OutOfMemory,
};

pub const Host = struct {
    lua: *Lua,

    pub fn init(allocator: std.mem.Allocator, config: *Config) !Host {
        const lua = try Lua.init(allocator);
        errdefer lua.deinit();
        lua.openLibs();
        api.register(lua, config);
        return .{ .lua = lua };
    }

    pub fn deinit(self: *Host) void {
        self.lua.deinit();
    }

    /// Loads and runs a Lua file.
    pub fn runFile(self: *Host, path: [:0]const u8) Error!void {
        const top = self.lua.getTop();
        defer self.lua.setTop(top);

        self.lua.pushFunction(zlua.wrap(messageHandler));
        const handler = self.lua.getTop();

        self.lua.loadFile(path) catch |err| switch (err) {
            error.LuaFile => return error.ConfigNotReadable,
            error.OutOfMemory => return error.OutOfMemory,
            else => {
                logLuaError(self.lua, "could not load config");
                return error.ConfigSyntax;
            },
        };
        return self.call(handler);
    }

    pub fn runString(self: *Host, source: [:0]const u8) Error!void {
        const top = self.lua.getTop();
        defer self.lua.setTop(top);

        self.lua.pushFunction(zlua.wrap(messageHandler));
        const handler = self.lua.getTop();

        self.lua.loadString(source) catch |err| {
            if (self.log_errors) logLuaError(self.lua, "could not load chunk");
            return if (err == error.OutOfMemory) error.OutOfMemory else error.ConfigSyntax;
        };
        return self.call(handler);
    }

    /// Calls the chunk on top of the stack in protected mode.
    fn call(self: *Host, handler: i32) Error!void {
        self.lua.protectedCall(.{ .msg_handler = handler }) catch |err| {
            logLuaError(self.lua, "script error");
            return if (err == error.OutOfMemory) error.OutOfMemory else error.ConfigRuntime;
        };
    }
};

/// Logs the error message that Lua left on top of the stack.
fn logLuaError(lua: *Lua, what: []const u8) void {
    const msg = lua.toString(-1) catch "(error object is not a string)";
    log.err("{s}:\n{s}", .{ what, msg });
}

/// Appends a stack traceback.
fn messageHandler(lua: *Lua) i32 {
    const msg = lua.toString(1) catch null;

    if (msg != null) {
        lua.traceback(lua, msg, 1);
    } else if (!lua.isNoneOrNil(1)) {
        if (lua.callMeta(1, "__tostring")) |_| {
            if (lua.typeOf(-1) != .string) {
                _ = lua.pushString("(error object is a non-string value)");
            }
        } else |_| {
            _ = lua.pushString("(error object is a non-string value)");
        }
    }

    return 1;
}
