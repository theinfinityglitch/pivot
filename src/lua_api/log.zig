const std = @import("std");
const zlua = @import("zlua");
const Lua = zlua.Lua;

pub fn register(lua: *Lua) void {
    lua.pushFunction(zlua.wrap(pivotLog));
    lua.setField(-2, "log");
}

fn pivotLog(lua: *Lua) i32 {
    const message = lua.checkString(1);
    std.log.scoped(.script).info("{s}", .{message});
    return 0;
}
