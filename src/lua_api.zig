const std = @import("std");
const log = std.log.scoped(.lua_api);

const zlua = @import("zlua");
const Lua = zlua.Lua;

pub fn register(lua: *Lua) void {
    lua.newTable();
    lua.pushFunction(zlua.wrap(pivotLog));
    lua.setField(-2, "log");
    lua.setGlobal("pivot");
}

/// Test function to log via API.
fn pivotLog(lua: *Lua) i32 {
    const message = lua.checkString(1);
    log.info("{s}", .{message});
    return 0;
}
