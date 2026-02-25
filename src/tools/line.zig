//! Инструмент «Линия»: создаёт линию в позиции клика.

const Canvas = @import("../Canvas.zig");
const tool_interface = @import("../tool_interface.zig");
const shape = @import("../models/shape/shape.zig");

fn onClick(ctx: *const tool_interface.ToolContext) void {
    const canvas: *Canvas = @alignCast(@ptrCast(ctx.canvas));
    var obj = shape.createObject(canvas.document.allocator, .line) catch return;
    obj.setProperty(canvas.document.allocator, .{ .data = .{ .position = ctx.document_point } }) catch {
        obj.deinit(canvas.document.allocator);
        return;
    };
    canvas.document.addObject(obj) catch {
        obj.deinit(canvas.document.allocator);
        return;
    };
    canvas.requestRedraw();
}

pub const tool = tool_interface.Tool{ .onClick = onClick };
