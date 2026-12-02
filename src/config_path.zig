const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const Environ = std.process.Environ;
const fs_path = std.fs.path;
const log = std.log.scoped(.config_path);

const app_dir = "pivot";
const file_name = "init.lua";
const env_var = "PIVOT_CONFIG";

pub const Source = enum { flag, env, user, system };

pub const Found = struct {
    /// Absolute path to init.lua
    path: []const u8,
    source: Source,

    /// The directory holding init.lua
    pub fn dir(self: Found) []const u8 {
        return fs_path.dirname(self.path) orelse "/";
    }
};

pub fn find(arena: Allocator, io: Io, env: *const Environ.Map, flag: ?[]const u8) !?Found {
    if (flag) |p| return try explicit(arena, io, p, .flag);
    if (nonEmpty(env.get(env_var))) |p| return try explicit(arena, io, p, .env);

    if (try userConfigDir(arena, env)) |base| {
        if (try probe(arena, io, base)) |path| return .{ .path = path, .source = .user };
    }

    const dirs = nonEmpty(env.get("XDG_CONFIG_DIRS")) orelse "/etc/xdg";
    var it = std.mem.tokenizeScalar(u8, dirs, ':');
    while (it.next()) |base| {
        if (!fs_path.isAbsolute(base)) continue;
        if (try probe(arena, io, base)) |path| return .{ .path = path, .source = .system };
    }

    return null;
}

/// A path the user asked for by name.
fn explicit(arena: Allocator, io: Io, given: []const u8, source: Source) !Found {
    const path = if (fs_path.isAbsolute(given)) given else blk: {
        const cwd = try std.process.currentPathAlloc(io, arena);
        break :blk try fs_path.resolveAlloc(arena, &.{ cwd, given });
    };

    if (!isFile(io, path)) return switch (source) {
        .flag => error.ConfigFlagNotFound,
        .env => error.ConfigEnvNotFound,
        else => unreachable,
    };

    return .{ .path = path, .source = source };
}

/// `$XDG_CONFIG_HOME`, else `$HOME/.config`.
fn userConfigDir(arena: Allocator, env: *const Environ.Map) !?[]const u8 {
    if (nonEmpty(env.get("XDG_CONFIG_HOME"))) |dir| {
        if (fs_path.isAbsolute(dir)) return dir;
    }
    const home = nonEmpty(env.get("HOME")) orelse return null;
    return try std.fmt.allocPrint(arena, "{s}/.config", .{home});
}

/// `<base>/pivot/init.lua`, if that is a file.
fn probe(arena: Allocator, io: Io, base: []const u8) !?[]const u8 {
    const path = try std.fmt.allocPrint(arena, "{s}/{s}/{s}", .{ base, app_dir, file_name });
    if (isFile(io, path)) return path;
    log.debug("no config at {s}", .{path});
    return null;
}

/// Regular file (or a symlink to one)
fn isFile(io: Io, path: []const u8) bool {
    const stat = Io.Dir.cwd().statFile(io, path, .{}) catch return false;
    return stat.kind == .file;
}

fn nonEmpty(value: ?[]const u8) ?[]const u8 {
    const v = value orelse return null;
    return if (v.len == 0) null else v;
}
