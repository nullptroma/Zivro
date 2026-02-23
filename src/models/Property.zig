// Модель свойств объекта документа.
// Каждое свойство — отдельный тип в union; UI и RenderEngine работают с полиморфным Property.
// Комплексные значения (размер, радиусы) — один вариант свойства, а не несколько полей.

const basic_models = @import("basic_models.zig");
const Point2 = basic_models.Point2;
const Scale2 = basic_models.Scale2;
const Size = basic_models.Size;
const Radii = basic_models.Radii;

/// Одно свойство объекта: полиморфный union.
/// Варианты — целостные значения (size, radii), не разбитые на отдельные поля.
/// UI перебирает свойства и по тегу показывает нужный редактор;
/// RenderEngine по тегу фигуры читает нужные свойства для отрисовки.
pub const Property = union(enum) {
    // --- Общие для всех фигур (см. defaultCommonProperties) ---
    /// Левый верхний угол bbox для rect/path; центр для ellipse; начало для line.
    position: Point2,
    scale: Scale2,
    visible: bool,
    opacity: f32,
    locked: bool,

    // --- Прямоугольник: один вариант ---
    size: Size,

    // --- Эллипс: один вариант ---
    radii: Radii,

    // --- Линия: конечная точка (относительно position) ---
    end_point: Point2,

    // --- Визуал (опционально для будущего) ---
    fill_rgba: u32,
    stroke_rgba: u32,
};

const std = @import("std");

/// Общий набор свойств по умолчанию для любого объекта (одно место определения).
/// Конструкторы фигур добавляют сначала его, затем специфичные свойства.
pub fn defaultCommonProperties() []Property {
    return .{
        .{ .position = .{ .x = 0, .y = 0 } },
        .{ .scale = .{ .scale_x = 1, .scale_y = 1 } },
        .{ .visible = true },
        .{ .opacity = 1.0 },
        .{ .locked = false },
    };
}

test "Property is union" {
    const p: Property = .{ .opacity = 0.5 };
    try std.testing.expect(p == .opacity);
    try std.testing.expect(p.opacity == 0.5);
}

test "common properties" {
    const common = defaultCommonProperties();
    try std.testing.expect(common[0].position.x == 0);
    try std.testing.expect(common[2].visible == true);
}
