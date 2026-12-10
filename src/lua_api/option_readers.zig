const Context = @import("error_handling.zig").Context;

pub fn optString(ctx: *Context, table_index: i32, comptime name: [:0]const u8) error{Invalid}!?[:0]const u8 {
    const field = ctx.lua.getField(table_index, name);
    defer ctx.lua.pop(1);
    switch (field) {
        .nil => return null,
        .string => return ctx.lua.toString(-1) catch unreachable,
        else => return ctx.fail("{s}: '{s}' must be a string, got {s}", .{ ctx.name, name, ctx.lua.typeName(field) }),
    }
}

pub fn optInt(ctx: *Context, table_index: i32, comptime name: [:0]const u8, min: i64, max: i64) error{Invalid}!?i64 {
    const field = ctx.lua.getField(table_index, name);
    defer ctx.lua.pop(1);
    switch (field) {
        .nil => return null,
        .number => {},
        else => return ctx.fail("{s}: '{s}' must be an integer, got {s}", .{ ctx.name, name, ctx.lua.typeName(field) }),
    }
    const value = ctx.lua.toInteger(-1) catch {
        return ctx.fail("{s}: '{s}' must be a whole number", .{ ctx.name, name });
    };
    if (value < min or value > max) {
        return ctx.fail("{s}: '{s}' must be between {d} and {d}, got {d}", .{ ctx.name, name, min, max, value });
    }
    return value;
}
