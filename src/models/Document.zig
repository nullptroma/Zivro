const std = @import("std");
const basic_models = @import("basic_models.zig");
const properties = @import("Property.zig");
const Property = properties.Property;
const Size = basic_models.Size;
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
        for (self.objects.items) |*obj| obj.deinit(self.allocator);
        self.objects.deinit(self.allocator);
    }

    /// Добавить объект в слой (клонирует свойства в allocator слоя).
    pub fn addObject(self: *Layer, template: Object) !void {
        const obj = try template.clone(self.allocator);
        try self.objects.append(self.allocator, obj);
    }
};

/// Тип фигуры: определяет, как RenderEngine интерпретирует свойства и рисует объект.
pub const ShapeKind = enum {
    rect,
    ellipse,
    line,
    path,
};

/// Объект на слое: тип фигуры + список полиморфных свойств.
/// Типы объектов (прямоугольник, эллипс, линия) задаются конструкторами,
/// которые создают нужный набор свойств; UI и RenderEngine работают с union Property.
pub const Object = struct {
    shape: ShapeKind,
    properties: std.ArrayList(Property),

    /// Найти свойство по тегу и вернуть вариант union (caller делает switch).
    pub fn getProperty(self: Object, tag: std.meta.Tag(Property)) ?Property {
        for (self.properties.items) |prop| {
            if (std.meta.activeTag(prop) == tag) return prop;
        }
        return null;
    }

    /// Установить свойство: если уже есть с таким тегом — заменить, иначе добавить.
    pub fn setProperty(self: *Object, allocator: std.mem.Allocator, prop: Property) !void {
        for (self.properties.items, 0..) |*p, i| {
            if (std.meta.activeTag(p.*) == std.meta.activeTag(prop)) {
                self.properties.items[i] = prop;
                return;
            }
        }
        try self.properties.append(allocator, prop);
    }

    /// Клонировать объект (в т.ч. список свойств) для вставки в другой слой/документ.
    pub fn clone(self: Object, allocator: std.mem.Allocator) !Object {
        var list = std.ArrayList(Property).empty;
        errdefer list.deinit(allocator);
        try list.appendSlice(allocator, self.properties.items);
        return .{ .shape = self.shape, .properties = list };
    }

    pub fn deinit(self: *Object, allocator: std.mem.Allocator) void {
        self.properties.deinit(allocator);
        self.* = undefined;
    }

    /// Базовый объект с общим набором свойств (для внутреннего использования конструкторами).
    fn createWithCommon(allocator: std.mem.Allocator, shape: ShapeKind) !Object {
        const common = properties.defaultCommonProperties();
        var properties_list = std.ArrayList(Property).empty;
        errdefer properties_list.deinit(allocator);
        try properties_list.appendSlice(allocator, &common);
        return .{ .shape = shape, .properties = properties_list };
    }

    // --- Публичные конструкторы: базовый объект + одно свойство фигуры ---

    pub fn createRect(allocator: std.mem.Allocator) !Object {
        var obj = try createWithCommon(allocator, .rect);
        errdefer obj.deinit(allocator);
        try obj.properties.append(allocator, .{ .size = .{ .width = 100, .height = 100 } });
        return obj;
    }

    pub fn createEllipse(allocator: std.mem.Allocator) !Object {
        var obj = try createWithCommon(allocator, .ellipse);
        errdefer obj.deinit(allocator);
        try obj.properties.append(allocator, .{ .radii = .{ .x = 50, .y = 50 } });
        return obj;
    }

    pub fn createLine(allocator: std.mem.Allocator) !Object {
        var obj = try createWithCommon(allocator, .line);
        errdefer obj.deinit(allocator);
        try obj.properties.append(allocator, .{ .end_point = .{ .x = 100, .y = 0 } });
        return obj;
    }
};
