const std = @import("std");
const posix = std.posix;
const linux = std.os.linux;
const Io = std.Io;
const Allocator = std.mem.Allocator;
const log = std.log.scoped(.daemon);

const ipc = @import("ipc.zig");
const Client = @import("client.zig").Client;
const Panel = @import("panel.zig").Panel;
const Gfx = @import("gfx.zig").Gfx;
const Config = @import("config.zig").Config;
const Host = @import("host.zig").Host;
const Found = @import("config_path.zig").Found;

var wake_fd: posix.fd_t = -1;

fn onSignal(_: posix.SIG) callconv(.c) void {
    const one: u64 = 1;
    _ = linux.write(wake_fd, std.mem.asBytes(&one), @sizeOf(u64));
}

const State = struct {
    gpa: Allocator,
    client: *Client,
    gfx: *Gfx,
    config: *Config,
    host: Host,

    panel: ?*Panel = null,
    quit: bool = false,

    fn show(self: *State) bool {
        if (self.panel != null) return true;
        self.panel = Panel.create(self.gpa, self.client, self.gfx, self.config) catch |err| {
            log.err("could not open the panel: {t}", .{err});
            return false;
        };
        return true;
    }

    fn hide(self: *State) void {
        const panel = self.panel orelse return;
        panel.destroy();
        self.panel = null;
    }

    fn handle(self: *State, cmd: ipc.Command) []const u8 {
        const open_failed = "error could not open the surface";
        switch (cmd) {
            .toggle => if (self.panel != null) self.hide() else if (!self.show()) return open_failed,
            .show => if (!self.show()) return open_failed,
            .hide => self.hide(),
            .quit => {
                self.quit = true;
                return "ok quitting";
            },
            .status => {},
        }
        return if (self.panel != null) "ok visible" else "ok hidden";
    }

    fn hasWork(self: *const State) bool {
        const panel = self.panel orelse return false;
        return panel.closed or panel.needs_redraw;
    }

    fn tick(self: *State) void {
        const panel = self.panel orelse return;
        if (panel.closed) {
            log.info("compositor closed the panel", .{});
            self.hide();
        } else if (panel.needs_redraw) {
            panel.draw() catch |err| {
                log.err("draw failed: {t}", .{err});
                self.hide();
            };
        }
    }
};

pub fn runDaemon(gpa: Allocator, io: Io, path: []const u8, config_file: ?Found) !void {
    const rc = linux.eventfd(0, linux.EFD.CLOEXEC | linux.EFD.NONBLOCK);
    if (linux.errno(rc) != .SUCCESS) return error.EventFdFailed;
    wake_fd = @intCast(rc);

    const sa: posix.Sigaction = .{
        .handler = .{ .handler = onSignal },
        .mask = posix.sigemptyset(),
        .flags = 0,
    };
    posix.sigaction(.INT, &sa, null);
    posix.sigaction(.TERM, &sa, null);

    var client = try Client.init();
    defer client.deinit();
    var gfx = try Gfx.init(client.display);
    defer gfx.deinit();

    var server = try ipc.Server.init(io, path);
    defer server.deinit(); // closes the listener and removes the socket file
    log.info("listening on {s}", .{path});

    const config: *Config = try gpa.create(Config);
    defer gpa.destroy(config);

    std.log.info("height {}", .{config.panel.height});

    var host = try Host.init(gpa, config);
    defer host.deinit();

    if (config_file) |file| {
        const guard_path = try gpa.dupeSentinel(u8, file.path, 0);
        defer gpa.free(guard_path);
        try host.runFile(guard_path);
    }

    var state: State = .{ .gpa = gpa, .client = &client, .gfx = &gfx, .config = config, .host = host };
    defer state.hide();

    while (!state.quit) {
        const wl_events = try client.beginWait();

        var fds = [_]posix.pollfd{
            .{ .fd = wake_fd, .events = posix.POLL.IN, .revents = 0 },
            .{ .fd = server.fd(), .events = posix.POLL.IN, .revents = 0 },
            .{ .fd = client.fd(), .events = wl_events, .revents = 0 },
        };

        const timeout: i32 = if (state.hasWork()) 0 else -1;
        _ = posix.poll(&fds, timeout) catch 0;

        client.endWait(fds[2].revents) catch |err| {
            log.err("lost connection to the compositor: {t}", .{err});
            return err;
        };

        if (fds[0].revents != 0) {
            log.info("signal received", .{});
            break;
        }

        state.tick();

        if (fds[1].revents & posix.POLL.IN != 0) {
            var req: ipc.Server.Request = undefined;
            server.accept(&req) catch |err| {
                log.warn("dropped client: {t}", .{err});
                continue;
            };
            if (req.line.len == 0) {
                req.stream.close(io);
            } else if (req.command) |cmd| {
                const msg = state.handle(cmd);
                log.info("command: {t}", .{cmd});
                req.reply(io, "{s}", .{msg});
            } else {
                log.warn("unknown command: '{s}'", .{req.line});
                req.reply(io, "error unknown command", .{});
            }
        }
    }

    log.info("Quitting", .{});
}
