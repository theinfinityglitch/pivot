const Lua = @import("zlua").Lua;
const error_handling = @import("error_handling.zig");
const Diag = error_handling.Diag;

pub fn optString(lua: *Lua, table_index: i32, comptime name: [:0]const u8, ctx: []const u8, diag: *Diag) error{Invalid}!?[:0]const u8 {
    const field = lua.getField(table_index, name);
    defer lua.pop(1);
    switch (field) {
        .nil => return null,
        .string => return lua.toString(-1) catch unreachable,
        else => return diag.fail("{s}: '{s}' must be a string, got {s}", .{ ctx, name, lua.typeName(field) }),
    }
}

pub fn optInt(lua: *Lua, table_index: i32, comptime name: [:0]const u8, min: i64, max: i64, ctx: []const u8, diag: *Diag) error{Invalid}!?i64 {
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
