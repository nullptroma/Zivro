const std = @import("std");
const dvui = @import("dvui");
const Canvas = @import("Canvas.zig");

const WindowContext = @This();

allocator: std.mem.Allocator,
canvas: Canvas,

pub fn init(allocator: std.mem.Allocator) WindowContext {
    return .{
        .allocator = allocator,
        .canvas = Canvas.init(allocator),
    };
}

pub fn fillRandomColor(self: *WindowContext) !void {
    try self.canvas.fillRandomColor();
}

/// Отобразить canvas в UI
pub fn render(self: WindowContext, rect: dvui.Rect.Physical) !void {
    try self.canvas.render(rect);
}

pub fn deinit(self: *WindowContext) void {
    self.canvas.deinit();
}
