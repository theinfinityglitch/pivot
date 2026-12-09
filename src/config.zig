const std = @import("std");
const Allocator = std.mem.Allocator;

pub const Config = struct {
    gpa: Allocator,

    panel: Panel,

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
        self.gpa.destroy(self);
    }
};
