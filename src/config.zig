const std = @import("std");
const Allocator = std.mem.Allocator;

pub const Config = struct {
    gpa: Allocator,

    panel: Panel,
    owned_namespace: ?[:0]u8 = null,

    pub const Panel = struct {
        width: u32 = 640,
        height: u32 = 320,
        namespace: [*:0]const u8 = "pivot",
    };

    pub fn init(gpa: Allocator) !*Config {
        const config: *Config = try gpa.create(Config);
        errdefer gpa.destroy(config);

        config.* = .{
            .gpa = gpa,
            .panel = .{},
        };

        return config;
    }

    pub fn deinit(self: *Config) void {
        if (self.owned_namespace) |namespace| self.gpa.free(namespace);
        self.gpa.destroy(self);
    }

    /// Applies panel options, retaining ownership of any dynamic namespace.
    pub fn updatePanel(self: *Config, panel: Panel) Allocator.Error!void {
        const current_namespace = self.panel.namespace;
        const namespace_changed = !std.mem.eql(
            u8,
            std.mem.span(panel.namespace),
            std.mem.span(self.panel.namespace),
        );

        const new_namespace = if (namespace_changed)
            try self.gpa.dupeSentinel(u8, std.mem.span(panel.namespace), 0)
        else
            null;

        if (namespace_changed) {
            if (self.owned_namespace) |old_namespace| self.gpa.free(old_namespace);
            self.owned_namespace = new_namespace;
        }

        self.panel = panel;
        if (new_namespace) |namespace| self.panel.namespace = namespace;
        if (!namespace_changed) self.panel.namespace = current_namespace;
    }
};
