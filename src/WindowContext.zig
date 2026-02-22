const std = @import("std");
const Canvas = @import("Canvas.zig");
const CpuRenderEngine = @import("render/CpuRenderEngine.zig");
const Document = @import("models/Document.zig");

const WindowContext = @This();

allocator: std.mem.Allocator,
canvas: Canvas,
cpu_render: *CpuRenderEngine,
frame_index: u64,
/// Открытые документы в текущем окне
documents: std.ArrayList(Document),

pub fn init(allocator: std.mem.Allocator) !WindowContext {
    var self: WindowContext = undefined;
    self.allocator = allocator;

    self.cpu_render = try allocator.create(CpuRenderEngine);
    errdefer allocator.destroy(self.cpu_render);
    self.cpu_render.* = CpuRenderEngine.init(allocator, .Squares);

    self.canvas = Canvas.init(allocator, self.cpu_render.renderEngine());

    self.frame_index = 0;
    self.documents = std.ArrayList(Document).empty;

    return self;
}

pub fn deinit(self: *WindowContext) void {
    for (self.documents.items) |*doc| doc.deinit();
    self.documents.deinit(self.allocator);
    self.canvas.deinit();
    self.allocator.destroy(self.cpu_render);
}
