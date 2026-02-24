const Document = @import("../../models/Document.zig");
const pipeline = @import("pipeline.zig");
const DrawContext = pipeline.DrawContext;

const Object = Document.Object;

/// Рисует дугу (заглушка: пока не реализовано).
pub fn draw(_: *DrawContext, _: *const Object) void {}
