const std = @import("std");
const Object = @import("../Object.zig");
const Property = @import("../Property.zig").Property;
const PropertyData = @import("../Property.zig").Data;
const Point2_f = @import("../basic_models.zig").Point2_f;
const Rect_f = @import("../basic_models.zig").Rect_f;
const shape_mod = @import("shape.zig");

/// Точки ломаной по умолчанию.
pub const default_points = [_]Point2_f{
    .{ .x = 0, .y = 0 },
    .{ .x = 80, .y = 0 },
    .{ .x = 80, .y = 60 },
};

/// Теги обязательных свойств.
pub fn getRequiredTags() []const std.meta.Tag(PropertyData) {
    return &[_]std.meta.Tag(PropertyData){
        .points,
    };
}

/// Добавляет к объекту свойства по умолчанию для ломаной.
pub fn appendDefaultShapeProperties(allocator: std.mem.Allocator, obj: *Object) !void {
    var points = std.ArrayList(Point2_f).empty;
    try points.appendSlice(allocator, &default_points);
    try obj.properties.append(allocator, .{ .data = .{ .points = points } });
    try obj.properties.append(allocator, .{ .data = .{ .closed = false } });
    try obj.properties.append(allocator, .{ .data = .{ .filled = true } });
    try obj.properties.append(allocator, .{ .data = .{ .fill_rgba = obj.getProperty(.stroke_rgba).?.stroke_rgba } });
}

/// Локальные границы: AABB по точкам.
pub fn getLocalBounds(obj: *const Object) !Rect_f {
    try shape_mod.ensure(obj, .broken);
    const p = obj.getProperty(.points).?;
    if (p.points.items.len == 0) return error.EmptyPoints;
    var min_x: f32 = p.points.items[0].x;
    var max_x: f32 = min_x;
    var min_y: f32 = p.points.items[0].y;
    var max_y: f32 = min_y;
    for (p.points.items[1..]) |pt| {
        min_x = @min(min_x, pt.x);
        max_x = @max(max_x, pt.x);
        min_y = @min(min_y, pt.y);
        max_y = @max(max_y, pt.y);
    }
    return .{
        .x = min_x,
        .y = min_y,
        .w = max_x - min_x,
        .h = max_y - min_y,
    };
}
