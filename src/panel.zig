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

const vertexShaderSource =
    \\#version 330 core
    \\layout (location = 0) in vec3 aPos;
    \\void main()
    \\{
    \\   gl_Position = vec4(aPos.x, aPos.y, aPos.z, 1.0);
    \\}
;
const fragmentShaderSource =
    \\#version 330 core
    \\out vec4 FragColor;
    \\void main()
    \\{
    \\   FragColor = vec4(1.0f, 0.5f, 0.2f, 1.0f);
    \\}
;

pub const Panel = struct {
    gpa: Allocator,
    gfx: *Gfx,
    config: *Config,

    surface: *wl.Surface,
    layer_surface: *zwlr.LayerSurfaceV1,
    target: ?Target = null,
    size: Size = .{},

    configured: bool = false,
    closed: bool = false,
    needs_redraw: bool = false,

    // Idk where to put these rn
    shader_program: u32,
    vao: u32,

    const Target = struct {
        window: *wl.EglWindow,
        surface: egl.Surface,
        width: u32,
        height: u32,
    };

    const Size = struct {
        width: u32 = 0,
        height: u32 = 0,
    };

    pub fn create(gpa: Allocator, client: *Client, gfx: *Gfx, config: *Config) !*Panel {
        const panel = try gpa.create(Panel);
        errdefer gpa.destroy(panel);

        const surface = try client.compositor.createSurface();
        errdefer surface.destroy();

        const layer_surface = try client.layer_shell.getLayerSurface(surface, null, .overlay, config.panel.namespace);
        errdefer layer_surface.destroy();

        panel.* = .{
            .gpa = gpa,
            .gfx = gfx,
            .config = config,
            .surface = surface,
            .layer_surface = layer_surface,
            .shader_program = 0,
            .vao = 0,
        };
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

        if (target.width != self.size.width or target.height != self.size.height) {
            target.window.resize(@intCast(self.size.width), @intCast(self.size.height), 0, 0);
            target.width = self.size.width;
            target.height = self.size.height;
        }

        gl.Viewport(0, 0, @intCast(target.width), @intCast(target.height));
        gl.ClearColor(0.074, 0.074, 0.092, 1.0);
        gl.Clear(gl.COLOR_BUFFER_BIT);

        gl.UseProgram(self.shader_program);
        gl.BindVertexArray(self.vao);
        gl.DrawArrays(gl.TRIANGLES, 0, 3);

        try self.gfx.swap(target.surface);
    }

    fn createTarget(self: *Panel) !void {
        const window = try wl.EglWindow.create(
            self.surface,
            @intCast(self.size.width),
            @intCast(self.size.height),
        );
        errdefer window.destroy();
        const surface = try self.gfx.createSurface(window);
        errdefer self.gfx.destroySurface(surface);
        try self.gfx.bind(surface);

        // Create and compile shaders
        // I'm pretty sure that this is the worst place to put it. But oh well
        const vertex_shader = gl.CreateShader(gl.VERTEX_SHADER);
        gl.ShaderSource(vertex_shader, 1, @ptrCast(&vertexShaderSource), null);
        gl.CompileShader(vertex_shader);

        const fragment_shader = gl.CreateShader(gl.FRAGMENT_SHADER);
        gl.ShaderSource(fragment_shader, 1, @ptrCast(&fragmentShaderSource), null);
        gl.CompileShader(fragment_shader);

        // Create the shader program and link
        const shader_program = gl.CreateProgram();
        gl.AttachShader(shader_program, vertex_shader);
        gl.AttachShader(shader_program, fragment_shader);
        gl.LinkProgram(shader_program);

        // Clean up shaders
        gl.DeleteShader(vertex_shader);
        gl.DeleteShader(fragment_shader);

        const vertices = [_]f32{
            -0.5, -0.5, 0.0, // Bottom left
            0.5, -0.5, 0.0, // Bottom right
            0.0, 0.5, 0.0, // Top
        };

        var vao: gl.uint = 0;
        var vbo: gl.uint = 0;
        gl.GenVertexArrays(1, @ptrCast(&vao));
        gl.GenBuffers(1, @ptrCast(&vbo));

        gl.BindVertexArray(vao);
        gl.BindBuffer(gl.ARRAY_BUFFER, vbo);
        gl.BufferData(gl.ARRAY_BUFFER, @sizeOf(@TypeOf(vertices)), &vertices, gl.STATIC_DRAW);

        gl.VertexAttribPointer(0, 3, gl.FLOAT, gl.FALSE, 3 * @sizeOf(f32), 0);
        gl.EnableVertexAttribArray(0);

        self.shader_program = shader_program;
        self.vao = vao;

        self.target = .{
            .window = window,
            .surface = surface,
            .width = self.size.width,
            .height = self.size.height,
        };
    }
};

fn layerSurfaceListener(layer_surface: *zwlr.LayerSurfaceV1, event: zwlr.LayerSurfaceV1.Event, panel: *Panel) void {
    const defaults: Config.Panel = .{};
    switch (event) {
        .configure => |c| {
            const requested = panel.config.panel;

            panel.size.width = if (c.width != 0)
                c.width
            else if (requested.width != 0)
                requested.width
            else
                defaults.width;

            panel.size.height = if (c.height != 0)
                c.height
            else if (requested.height != 0)
                requested.height
            else
                defaults.height;

            layer_surface.ackConfigure(c.serial);
            panel.configured = true;
            panel.needs_redraw = true;
        },
        .closed => panel.closed = true,
    }
}
