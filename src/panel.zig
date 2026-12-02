const std = @import("std");
const Allocator = std.mem.Allocator;
const log = std.log.scoped(.panel);

const wayland = @import("wayland");
const wl = wayland.client.wl;
const zwlr = wayland.client.zwlr;
const egl = @import("egl.zig");
const gl = @import("gl");
const Client = @import("client.zig").Client;
const Gfx = @import("gfx.zig").Gfx;
const Config = @import("config.zig").Config;

pub const Panel = struct {
    gpa: Allocator,
    gfx: *Gfx,
    config: *Config,

    surface: *wl.Surface,
    layer_surface: *zwlr.LayerSurfaceV1,
    target: ?Target = null,

    configured: bool = false,
    closed: bool = false,
    needs_redraw: bool = false,

    const Target = struct {
        window: *wl.EglWindow,
        surface: egl.Surface,
        width: u32,
        height: u32,
    };

    pub fn create(gpa: Allocator, client: *Client, gfx: *Gfx, config: *Config) !*Panel {
        const panel = try gpa.create(Panel);
        errdefer gpa.destroy(panel);

        const surface = try client.compositor.createSurface();
        errdefer surface.destroy();

        const layer_surface = try client.layer_shell.getLayerSurface(surface, null, .overlay, config.panel.namespace);
        errdefer layer_surface.destroy();

        panel.* = .{ .gpa = gpa, .gfx = gfx, .config = config, .surface = surface, .layer_surface = layer_surface };
        layer_surface.setListener(*Panel, layerSurfaceListener, panel);

        layer_surface.setSize(config.panel.width, config.panel.height);
        layer_surface.setAnchor(.{});
        layer_surface.setExclusiveZone(-1);
        layer_surface.setKeyboardInteractivity(.on_demand);

        surface.commit();

        return panel;
    }

    pub fn destroy(self: *Panel) void {
        if (self.target) |target| {
            self.gfx.destroySurface(target.surface);
            target.window.destroy();
        }

        self.layer_surface.destroy();
        self.surface.destroy();
        self.gpa.destroy(self);
    }

    pub fn draw(self: *Panel) !void {
        self.needs_redraw = false;
        if (!self.configured) return;

        if (self.target == null) try self.createTarget();
        const target = &self.target.?;

        if (target.width != self.config.panel.width or target.height != self.config.panel.height) {
            target.window.resize(@intCast(self.config.panel.width), @intCast(self.config.panel.height), 0, 0);
            target.width = self.config.panel.width;
            target.height = self.config.panel.height;
        }

        gl.Viewport(0, 0, @intCast(target.width), @intCast(target.height));
        gl.ClearColor(0.074, 0.074, 0.092, 1.0);
        gl.Clear(gl.COLOR_BUFFER_BIT);

        try self.gfx.swap(target.surface);
    }

    fn createTarget(self: *Panel) !void {
        const window = try wl.EglWindow.create(
            self.surface,
            @intCast(self.config.panel.width),
            @intCast(self.config.panel.height),
        );
        errdefer window.destroy();
        const surface = try self.gfx.createSurface(window);
        errdefer self.gfx.destroySurface(surface);
        try self.gfx.bind(surface);
        self.target = .{
            .window = window,
            .surface = surface,
            .width = self.config.panel.width,
            .height = self.config.panel.height,
        };
    }
};

fn layerSurfaceListener(layer_surface: *zwlr.LayerSurfaceV1, event: zwlr.LayerSurfaceV1.Event, panel: *Panel) void {
    const default_config: Config = .{};

    switch (event) {
        .configure => |c| {
            panel.config.panel.width = if (c.width != 0) c.width else default_config.panel.width;
            panel.config.panel.height = if (c.height != 0) c.height else default_config.panel.height;
            layer_surface.ackConfigure(c.serial);
            panel.configured = true;
            panel.needs_redraw = true;
        },
        .closed => panel.closed = true,
    }
}
