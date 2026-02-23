const std = @import("std");
const basic_models = @import("basic_models.zig");
const Size = basic_models.Size;
const Document = @This();

pub const Object = @import("Object.zig");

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

pub fn addShape(self: *Document, parent: ?*Object, shape: Object.ShapeKind) !void {
    const obj = switch (shape) {
        .line => try Object.createLine(self.allocator),
        .ellipse => try Object.createEllipse(self.allocator),
        .broken => try Object.createBrokenLine(self.allocator),
        .arc => return error.ArcNotImplemented,
    };
    if (parent) |p| {
        try p.addChild(self.allocator, obj);
    } else {
        try self.addObject(obj);
    }
}
