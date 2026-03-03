const std = @import("std");
const Property = @import("../Property.zig").Property;
const PropertyData = @import("../Property.zig").Data;

/// Теги свойств — те же, что фигура добавляет к стандартным (из default_shape_properties).
pub fn tagsFromProperties(comptime props: []const Property) [props.len]std.meta.Tag(PropertyData) {
    var result: [props.len]std.meta.Tag(PropertyData) = undefined;
    for (props, &result) |p, *r| r.* = std.meta.activeTag(p.data);
    return result;
}
