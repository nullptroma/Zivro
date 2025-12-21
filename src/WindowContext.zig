const std = @import("std");
const Canvas = @import("Canvas.zig");
const CpuRenderEngine = @import("render/CpuRenderEngine.zig");

const WindowContext = @This();

allocator: std.mem.Allocator,
canvas: Canvas,
cpu_render: *CpuRenderEngine,
frame_index: u64,

pub fn init(allocator: std.mem.Allocator) !WindowContext {
    var self: WindowContext = undefined;
    self.allocator = allocator;

    self.cpu_render = try allocator.create(CpuRenderEngine);
    errdefer allocator.destroy(self.cpu_render);
    self.cpu_render.* = CpuRenderEngine.init(allocator, .Gradient);

    self.canvas = Canvas.init(allocator, self.cpu_render.renderEngine());

    self.frame_index = 0;

    return self;
}

pub fn deinit(self: *WindowContext) void {
    self.canvas.deinit();
    self.allocator.destroy(self.cpu_render);
}
