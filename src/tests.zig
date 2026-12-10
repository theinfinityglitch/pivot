const std = @import("std");
const Config = @import("config.zig").Config;
const Host = @import("host.zig").Host;
const Command = @import("ipc.zig").Command;

test "Config defaults and owns replaced namespace strings" {
    const config = try Config.init(std.testing.allocator);
    defer config.deinit();

    try std.testing.expectEqual(@as(u32, 640), config.panel.width);
    try std.testing.expectEqual(@as(u32, 320), config.panel.height);
    try std.testing.expectEqualStrings("pivot", std.mem.span(config.panel.namespace));
    try std.testing.expect(config.owned_namespace == null);

    try config.updatePanel(.{ .namespace = "custom", .width = 800, .height = 400 });
    try std.testing.expectEqualStrings("custom", std.mem.span(config.panel.namespace));
    try std.testing.expect(config.owned_namespace != null);

    try config.updatePanel(.{ .namespace = "next", .width = 800, .height = 400 });
    try std.testing.expectEqualStrings("next", std.mem.span(config.panel.namespace));
}

test "Host.runString applies Lua API options and owns namespace strings" {
    const config = try Config.init(std.testing.allocator);
    defer config.deinit();
    var host = try Host.init(std.testing.allocator, config);
    defer host.deinit();

    try host.runString("pivot.window({ namespace = string.rep('p', 64), width = 900, height = 450 }); collectgarbage('collect')");

    try std.testing.expectEqual(@as(u32, 900), config.panel.width);
    try std.testing.expectEqual(@as(u32, 450), config.panel.height);
    try std.testing.expectEqualStrings("pppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppp", std.mem.span(config.panel.namespace));
    try std.testing.expect(config.owned_namespace != null);

    try host.runString("pivot.window({ width = 700 })");
    try std.testing.expectEqual(@as(u32, 700), config.panel.width);
    try std.testing.expectEqual(@as(u32, 450), config.panel.height);
}

test "Host.runString keeps config unchanged when API options are invalid" {
    const config = try Config.init(std.testing.allocator);
    defer config.deinit();
    var host = try Host.init(std.testing.allocator, config);
    defer host.deinit();

    try host.runString("pivot.window({ width = 800 })");
    const old_namespace = config.panel.namespace;
    const old_height = config.panel.height;

    try host.runString("local ok, err = pcall(function() pivot.window({ width = 'bad' }) end); assert(not ok); assert(string.find(err, 'pivot.window:'))");

    try std.testing.expectEqual(@as(u32, 800), config.panel.width);
    try std.testing.expectEqual(old_height, config.panel.height);
    try std.testing.expectEqual(old_namespace, config.panel.namespace);
}

test "IPC command parser accepts known commands and trims whitespace" {
    try std.testing.expectEqual(Command.show, Command.parse(" show\r\n").?);
    try std.testing.expectEqual(Command.quit, Command.parse("quit").?);
    try std.testing.expectEqual(@as(?Command, null), Command.parse("restart"));
    try std.testing.expectEqual(@as(?Command, null), Command.parse("show now"));
}
