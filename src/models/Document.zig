const std = @import("std");
const basic_models = @import("basic_models.zig");
const properties = @import("Property.zig");
const Property = properties.Property;
const PropertyData = properties.Data;
const Point2 = basic_models.Point2;
const Size = basic_models.Size;
const Object = @import("Object.zig");
const Document = @This();

size: Size,
allocator: std.mem.Allocator,
objects: std.ArrayList(Object),

pub fn init(allocator: std.mem.Allocator, size: Size) Document {
    return .{
        .size = size,
        .allocator = allocator,
        .objects = std.ArrayList(Object).empty,
    };
}

pub fn deinit(self: *Document) void {
    for (self.objects.items) |*obj| obj.deinit(self.allocator);
    self.objects.deinit(self.allocator);
}

pub fn addObject(self: *Document, template: Object) !void {
    const obj = try template.clone(self.allocator);
    try self.objects.append(self.allocator, obj);
}
