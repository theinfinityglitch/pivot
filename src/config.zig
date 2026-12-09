pub const Config = struct {
    panel: Panel = .{},

    pub const Panel = struct {
        width: u32 = 640,
        height: u32 = 320,
        namespace: [*:0]const u8 = "pivot",
    };
};
