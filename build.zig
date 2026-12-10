const std = @import("std");
const Scanner = @import("wayland").Scanner;

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const scanner = Scanner.create(b, .{});
    scanner.addSystemProtocol("stable/xdg-shell/xdg-shell.xml");
    scanner.addCustomProtocol(b.path("protocols/wlr-layer-shell-unstable-v1.xml"));
    scanner.generate("wl_compositor", 4);
    scanner.generate("wl_output", 4);
    scanner.generate("zwlr_layer_shell_v1", 5);

    const wayland = b.createModule(.{ .root_source_file = scanner.result });

    const gl = @import("zigglgen").generateModule(b, .{
        .api = .gl,
        .version = .@"3.3",
        .profile = .core,
    });

    const zlua = b.dependency("zlua", .{
        .target = target,
        .optimize = optimize,
        .lang = .luajit,
    });

    const exe_mod = b.addModule("pivot", .{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .imports = &.{
            .{ .name = "wayland", .module = wayland },
            .{ .name = "gl", .module = gl },
            .{ .name = "zlua", .module = zlua.module("zlua") },
        },
    });

    exe_mod.linkSystemLibrary("wayland-client", .{});
    exe_mod.linkSystemLibrary("wayland-egl", .{});
    exe_mod.linkSystemLibrary("egl", .{});

    const exe = b.addExecutable(.{ .name = "pivot", .root_module = exe_mod });
    b.installArtifact(exe);

    const exe_check = b.addExecutable(.{
        .name = "pivot",
        .root_module = exe_mod,
    });

    const run_step = b.step("run", "Run the app");

    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);

    run_cmd.step.dependOn(b.getInstallStep());

    run_cmd.addPassthruArgs();
    const test_mod = b.createModule(.{
        .root_source_file = b.path("src/tests.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .imports = &.{.{ .name = "zlua", .module = zlua.module("zlua") }},
    });
    const exe_tests = b.addTest(.{
        .root_module = test_mod,
    });

    const run_exe_tests = b.addRunArtifact(exe_tests);
    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_exe_tests.step);

    const check = b.step("check", "Check if foo compiles");
    check.dependOn(&exe_check.step);
}
