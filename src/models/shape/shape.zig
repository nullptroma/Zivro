const std = @import("std");
const Object = @import("../Object.zig");
const Property = @import("../Property.zig").Property;
const PropertyData = @import("../Property.zig").Data;
const defaultCommonProperties = Object.defaultCommonProperties;
const basic_models = @import("../basic_models.zig");
const Point2_f = basic_models.Point2_f;
const line = @import("line.zig");
const ellipse = @import("ellipse.zig");
const broken = @import("broken.zig");
pub const Rect = basic_models.Rect_f;

/// Добавляет к объекту список свойств фигуры. Для .points дублирует слайс (объект владеет).
fn appendShapeProperties(allocator: std.mem.Allocator, obj: *Object, props: []const Property) !void {
    for (props) |prop| {
        if (prop.data == .points) {
            const pts = prop.data.points;
            const copy = try allocator.alloc(Point2_f, pts.len);
            @memcpy(copy, pts);
            try obj.properties.append(allocator, .{ .data = .{ .points = copy } });
        } else {
            try obj.properties.append(allocator, prop);
        }
    }
}

/// Создаёт объект с дефолтными общими и фигурными свойствами.
pub fn createObject(allocator: std.mem.Allocator, shape_kind: Object.ShapeKind) !Object {
    var obj = try createWithCommonProperties(allocator, shape_kind);
    errdefer obj.deinit(allocator);
    switch (shape_kind) {
        .line => try appendShapeProperties(allocator, &obj, &line.default_shape_properties),
        .ellipse => try appendShapeProperties(allocator, &obj, &ellipse.default_shape_properties),
        .broken => {
            try appendShapeProperties(allocator, &obj, &broken.default_shape_properties);
            try obj.setProperty(allocator, .{ .data = .{ .fill_rgba = obj.getProperty(.stroke_rgba).?.stroke_rgba } });
        },
    }
    return obj;
}

fn createWithCommonProperties(allocator: std.mem.Allocator, shape_kind: Object.ShapeKind) !Object {
    var properties_list = std.ArrayList(Property).empty;
    errdefer properties_list.deinit(allocator);
    for (defaultCommonProperties) |prop| try properties_list.append(allocator, prop);
    return .{
        .id = 0,
        .shape = shape_kind,
        .properties = properties_list,
        .children = std.ArrayList(Object).empty,
    };
}

/// Проверяет тип объекта и наличие обязательных свойств.
pub fn ensure(obj: *const Object, expected_kind: Object.ShapeKind) !void {
    if (obj.shape != expected_kind) return error.WrongShapeKind;
    const tags = requiredTagsFor(expected_kind);
    for (tags) |tag| {
        if (obj.getProperty(tag) == null) return error.MissingRequiredProperty;
    }
}

/// Обязательные теги = те свойства, которые фигура добавляет к общим (из default_shape_properties).
fn requiredTagsFor(kind: Object.ShapeKind) []const std.meta.Tag(PropertyData) {
    return switch (kind) {
        .line => &line.required_tags,
        .ellipse => &ellipse.required_tags,
        .broken => &broken.required_tags,
    };
}

/// Локальные границы (AABB).
pub fn getLocalBounds(obj: *const Object) !Rect {
    return switch (obj.shape) {
        .line => line.getLocalBounds(obj),
        .ellipse => ellipse.getLocalBounds(obj),
        .broken => broken.getLocalBounds(obj),
    };
}

test "getLocalBounds" {
    const shape = @This();
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    var line_obj = try shape.createObject(allocator, .line);
    defer line_obj.deinit(allocator);
    const line_bounds = try getLocalBounds(&line_obj);
    try std.testing.expect(line_bounds.x == 0);
    try std.testing.expect(line_bounds.y == 0);
    try std.testing.expect(line_bounds.w == 100);
    try std.testing.expect(line_bounds.h == 200);

    var ellipse_obj = try shape.createObject(allocator, .ellipse);
    defer ellipse_obj.deinit(allocator);
    const ellipse_bounds = try getLocalBounds(&ellipse_obj);
    try std.testing.expect(ellipse_bounds.x == -50);
    try std.testing.expect(ellipse_bounds.y == -50);
    try std.testing.expect(ellipse_bounds.w == 100);
    try std.testing.expect(ellipse_bounds.h == 100);

    var broken_obj = try shape.createObject(allocator, .broken);
    defer broken_obj.deinit(allocator);
    const broken_bounds = try getLocalBounds(&broken_obj);
    try std.testing.expect(broken_bounds.x == 0);
    try std.testing.expect(broken_bounds.y == 0);
    try std.testing.expect(broken_bounds.w == 80);
    try std.testing.expect(broken_bounds.h == 60);
}
