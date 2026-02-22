const std = @import("std");
const basic_models = @import("basic_models.zig");
const Size = basic_models.Size;
const ObjectCommon = basic_models.ObjectCommon;
const Point2 = basic_models.Point2;

const Document = @This();

size: Size,
allocator: std.mem.Allocator,
layers: std.ArrayList(Layer),

pub fn init(allocator: std.mem.Allocator, size: Size) Document {
    return .{
        .size = size,
        .allocator = allocator,
        .layers = std.ArrayList(Layer).empty,
    };
}

pub fn deinit(self: *Document) void {
    for (self.layers.items) |*layer| layer.deinit();
    self.layers.deinit(self.allocator);
}

pub const Layer = struct {
    name: [64:0]u8 = .{0} ** 64,
    allocator: std.mem.Allocator,
    objects: std.ArrayList(Object),

    pub fn init(allocator: std.mem.Allocator) Layer {
        return .{
            .allocator = allocator,
            .objects = std.ArrayList(Object).empty,
        };
    }

    pub fn deinit(self: *Layer) void {
        self.objects.deinit(self.allocator);
    }
};

/// Объект на слое: общие свойства + полиморфные данные по тегу (path, rect, ellipse, ...).
/// Полиморфизм через tagged union — без наследования и vtable, диспетчеризация через switch (obj.data).
pub const Object = struct {
    common: ObjectCommon,
    data: Data,

    pub const Data = union(enum) {
        path: PathData,
        rect: RectData,
        ellipse: EllipseData,
    };

    /// Точки контура (заглушка; позже — владение через Layer/Document allocator)
    pub const PathData = struct {};

    pub const RectData = struct {
        width: f32,
        height: f32,
    };

    pub const EllipseData = struct {
        radius_x: f32,
        radius_y: f32,
    };
};
