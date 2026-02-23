// Левая панель: инструменты для активного документа (scaling, тип рендера).
const dvui = @import("dvui");
const WindowContext = @import("../WindowContext.zig");

pub fn leftPanel(ctx: *WindowContext) void {
    var panel = dvui.box(
        @src(),
        .{ .dir = .vertical },
        .{ .expand = .vertical, .min_size_content = .{ .w = 200 }, .background = true },
    );
    {
        dvui.label(@src(), "Tools", .{}, .{});

        const active_doc = ctx.activeDocument();
        if (active_doc) |doc| {
            const canvas = &doc.canvas;
            if (dvui.checkbox(@src(), &canvas.native_scaling, "Scaling", .{})) {}
            if (dvui.button(@src(), if (doc.cpu_render.type == .Gradient) "Gradient" else "Squares", .{}, .{})) {
                if (doc.cpu_render.type == .Gradient) {
                    doc.cpu_render.type = .Squares;
                } else {
                    doc.cpu_render.type = .Gradient;
                }
                canvas.redrawExample() catch {};
            }
        } else {
            dvui.label(@src(), "No document", .{}, .{});
        }
    }
    panel.deinit();
}
