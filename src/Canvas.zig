const std = @import("std");
const dvui = @import("dvui");
const Color = dvui.Color;

const Canvas = @This();

allocator: std.mem.Allocator,
texture: ?dvui.Texture = null,
width: u32 = 400,
height: u32 = 300,
pos: dvui.Point = dvui.Point{ .x = 0, .y = 0 },
scroll: dvui.ScrollInfo = .{
    .vertical = .given,
    .horizontal = .given,
    .virtual_size = .{ .w = 2000, .h = 2000 },
},

pub fn init(allocator: std.mem.Allocator) Canvas {
    return .{ .allocator = allocator };
}

pub fn deinit(self: *Canvas) void {
    if (self.texture) |texture| {
        dvui.Texture.destroyLater(texture);
        self.texture = null;
    }
}

/// Заполнить canvas градиентом
pub fn fillRandomColor(self: *Canvas) !void {
    // Выделить буфер пиксельных данных
    const pixels = try self.allocator.alloc(Color.PMA, @as(usize, self.width) * self.height);
    defer self.allocator.free(pixels);

    // Сгенерировать случайные цвета градиента
    var prng = std.Random.DefaultPrng.init(@intCast(std.time.microTimestamp()));
    const random = prng.random();
    const start_color = Color.PMA{ .r = random.int(u8), .g = random.int(u8), .b = random.int(u8), .a = 255 };
    const end_color = Color.PMA{ .r = random.int(u8), .g = random.int(u8), .b = random.int(u8), .a = 255 };

    var y: u32 = 0;
    while (y < self.height) : (y += 1) {
        var x: u32 = 0;
        while (x < self.width) : (x += 1) {
            const factor = @as(f32, @floatFromInt(x)) / @as(f32, @floatFromInt(self.width - 1));
            const r = @as(u8, @intFromFloat(@as(f32, @floatFromInt(start_color.r)) + factor * (@as(f32, @floatFromInt(end_color.r)) - @as(f32, @floatFromInt(start_color.r)))));
            const g = @as(u8, @intFromFloat(@as(f32, @floatFromInt(start_color.g)) + factor * (@as(f32, @floatFromInt(end_color.g)) - @as(f32, @floatFromInt(start_color.g)))));
            const b = @as(u8, @intFromFloat(@as(f32, @floatFromInt(start_color.b)) + factor * (@as(f32, @floatFromInt(end_color.b)) - @as(f32, @floatFromInt(start_color.b)))));
            pixels[y * self.width + x] = .{ .r = r, .g = g, .b = b, .a = 255 };
        }
    }

    // Удалить старую текстуру
    if (self.texture) |tex| {
        dvui.Texture.destroyLater(tex);
    }

    // Создать новую текстуру из пиксельных данных
    self.texture = try dvui.textureCreate(pixels, self.width, self.height, .linear);

    // Дать скроллам ощутимый диапазон сразу (минимум 2000x2000)
    self.scroll.virtual_size = .{
        .w = @max(2000, @as(f32, @floatFromInt(self.width))),
        .h = @max(2000, @as(f32, @floatFromInt(self.height))),
    };
}

/// Отобразить canvas в UI
pub fn render(self: Canvas, rect: dvui.Rect.Physical) !void {
    if (self.texture) |texture| {
        try dvui.renderTexture(texture, .{ .r = rect }, .{});
    }
}
