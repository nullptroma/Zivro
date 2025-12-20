const std = @import("std");
const builtin = @import("builtin");
const dvui = @import("dvui");
const dvui_ext = @import("./ui/dvui_ext.zig");
const SDLBackend = @import("sdl-backend");
const Document = @import("Document.zig");
const WindowContext = @import("WindowContext.zig");
const sdl_c = SDLBackend.c;
const Allocator = std.mem.Allocator;
const Color = dvui.Color;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    const allocator = gpa.allocator();

    var backend = try SDLBackend.initWindow(.{
        .allocator = allocator,
        .size = .{ .w = 800.0, .h = 600.0 },
        .title = "My DVUI App",
        .vsync = true,
    });
    defer backend.deinit();

    var win = try dvui.Window.init(@src(), allocator, backend.backend(), .{
        .theme = switch (backend.preferredColorScheme() orelse .light) {
            .light => dvui.Theme.builtin.adwaita_light,
            .dark => dvui.Theme.builtin.adwaita_dark,
        },
    });
    defer win.deinit();

    var ctx = WindowContext.init(allocator);
    defer ctx.deinit();

    var interrupted = false;

    main_loop: while (true) {
        // beginWait coordinates with waitTime below to run frames only when needed
        const nstime = win.beginWait(interrupted);

        // marks the beginning of a frame for dvui, can call dvui functions after this
        try win.begin(nstime);

        // send all SDL events to dvui for processing
        try backend.addAllEvents(&win);

        // if dvui widgets might not cover the whole window, then need to clear
        // the previous frame's render
        _ = SDLBackend.c.SDL_SetRenderDrawColor(backend.renderer, 0, 0, 0, 255);
        _ = SDLBackend.c.SDL_RenderClear(backend.renderer);

        const keep_running = gui_frame(&ctx);
        if (!keep_running) break :main_loop;

        // marks end of dvui frame, don't call dvui functions after this
        // - sends all dvui stuff to backend for rendering, must be called before renderPresent()
        const end_micros = try win.end(.{});

        // cursor management
        try backend.setCursor(win.cursorRequested());
        try backend.textInputRect(win.textInputRequested());

        // render frame to OS
        try backend.renderPresent();

        // waitTime and beginWait combine to achieve variable framerates
        const wait_event_micros = win.waitTime(end_micros);
        interrupted = try backend.waitEventTimeout(wait_event_micros);
    }
}

fn gui_frame(ctx: *WindowContext) bool {
    const canvas = &ctx.canvas;
    const ctrl: bool = dvui.currentWindow().modifiers.control();

    for (dvui.events()) |*e| {
        if (e.evt == .window and e.evt.window.action == .close) return false;
        if (e.evt == .app and e.evt.app.action == .quit) return false;
    }

    const root = dvui.box(
        @src(),
        .{ .dir = .horizontal },
        .{ .expand = .both, .background = true, .style = .window },
    );
    defer root.deinit();

    // Левая панель с фиксированной шириной
    var left_panel = dvui.box(@src(), .{ .dir = .vertical }, .{ .expand = .vertical, .min_size_content = .{ .w = 200 }, .background = true });
    {
        dvui.label(@src(), "Tools", .{}, .{});
        if (dvui.button(@src(), "Fill Random Color", .{}, .{})) {
            canvas.fillRandomGradient() catch |err| {
                std.debug.print("Error filling canvas: {}\n", .{err});
            };
            canvas.pos = .{ .x = 400, .y = 400 };
            canvas.zoom = dvui.windowNaturalScale();
        }
        if (dvui.checkbox(@src(), &canvas.native_scaling, "Scaling", .{})) {}
    }
    left_panel.deinit();

    // Правая панель - занимает оставшееся пространство
    const back = dvui.box(
        @src(),
        .{ .dir = .horizontal },
        .{ .expand = .both, .padding = dvui.Rect.all(12), .background = true },
    );
    {
        const fill_color = Color.black.opacity(0.25);
        var right_panel = dvui.box(
            @src(),
            .{ .dir = .vertical },
            .{
                .expand = .both,
                .background = true,
                .padding = dvui.Rect.all(5),
                .corner_radius = dvui.Rect.all(24),
                .color_fill = fill_color,
            },
        );
        {
            var textured = dvui_ext.texturedBox(right_panel.data().contentRectScale(), dvui.Rect.all(20));
            {
                var overlay = dvui.overlay(
                    @src(),
                    .{ .expand = .both },
                );
                {
                    var scroll = dvui.scrollArea(
                        @src(),
                        .{
                            .scroll_info = &canvas.scroll,
                            .vertical_bar = .auto,
                            .horizontal_bar = .auto,
                        },
                        .{
                            .expand = .both,
                            .background = false,
                        },
                    );
                    {
                        // Canvas область внутри scroll area (полный размер изображения).
                        // Важно: мы НЕ двигаем отдельный image-виджет под visible_rect;
                        // вместо этого рисуем частичную текстуру внутри этой области со сдвигом.
                        const natural_scale = dvui.windowNaturalScale();
                        const img_area_divider = if (canvas.native_scaling) 1 else natural_scale;
                        const img_size = canvas.getScaledImageSize();

                        var img_area = dvui.box(
                            @src(),
                            .{ .dir = .vertical },
                            .{
                                .background = false,
                                .margin = .{
                                    .x = @as(f32, @floatFromInt(img_size.x)) / img_area_divider,
                                    .y = @as(f32, @floatFromInt(img_size.y)) / img_area_divider,
                                    .w = @as(f32, @floatFromInt(img_size.x)) / img_area_divider,
                                    .h = @as(f32, @floatFromInt(img_size.y)) / img_area_divider,
                                },
                                .min_size_content = .{
                                    .w = @as(f32, @floatFromInt(img_size.w)) / img_area_divider,
                                    .h = @as(f32, @floatFromInt(img_size.h)) / img_area_divider,
                                },
                                .max_size_content = .{
                                    .w = @as(f32, @floatFromInt(img_size.w)) / img_area_divider,
                                    .h = @as(f32, @floatFromInt(img_size.h)) / img_area_divider,
                                },
                            },
                        );
                        defer img_area.deinit();

                        // Получить viewport и scroll offset
                        const viewport_rect = scroll.data().contentRect();
                        const scroll_current = dvui.Point{ .x = canvas.scroll.viewport.x, .y = canvas.scroll.viewport.y };

                        // viewport_rect/scroll_current — в natural единицах.
                        // Для расчёта видимой области в пикселях изображения переводим в physical.
                        const viewport_px = dvui.Rect{
                            .x = viewport_rect.x * img_area_divider,
                            .y = viewport_rect.y * img_area_divider,
                            .w = viewport_rect.w * img_area_divider,
                            .h = viewport_rect.h * img_area_divider,
                        };
                        const scroll_px = dvui.Point{
                            .x = scroll_current.x * img_area_divider,
                            .y = scroll_current.y * img_area_divider,
                        };

                        canvas.updateVisibleImageRect(viewport_px, scroll_px) catch |err| {
                            std.debug.print("updateVisibleImageRect error: {}\n", .{err});
                        };

                        // if (canvas.visible_rect) |vis| {
                        //     if (vis.w != 0 and vis.h != 0) {
                        //         const area_rs = img_area.data().contentRectScale();
                        //         var part_rs = area_rs;
                        //         part_rs.r = .{
                        //             .x = area_rs.r.x + @as(f32, @floatFromInt(vis.x)),
                        //             .y = area_rs.r.y + @as(f32, @floatFromInt(vis.y)),
                        //             .w = @as(f32, @floatFromInt(vis.w)),
                        //             .h = @as(f32, @floatFromInt(vis.h)),
                        //         };
                        //         canvas.render(part_rs) catch {};
                        //     }
                        // }
                        if (canvas.texture) |tex| {
                            _ = dvui.image(
                                @src(),
                                .{ .source = .{ .texture = tex } },
                                .{
                                    .expand = .both,
                                },
                            );
                        }

                        // Заблокировать события скролла, если нажат ctrl
                        if (ctrl) {
                            for (dvui.events()) |*e| {
                                switch (e.evt) {
                                    .mouse => |mouse| {
                                        const action = mouse.action;
                                        if (dvui.eventMatchSimple(e, scroll.data()) and (action == .wheel_x or action == .wheel_y)) {
                                            switch (action) {
                                                .wheel_y => |y| {
                                                    canvas.updateVisibleImageRect(viewport_px, scroll_px) catch {};
                                                    canvas.addZoom(y / 1000);
                                                    canvas.redrawGradient() catch {};
                                                },
                                                else => {},
                                            }
                                            e.handled = true;
                                        }
                                    },
                                    else => {},
                                }
                            }
                        }
                    }
                    scroll.deinit();

                    dvui.label(@src(), "Canvas", .{}, .{ .gravity_x = 0.5, .gravity_y = 0.0 });
                }
                overlay.deinit();
            }
            textured.deinit();
        }
        right_panel.deinit();
    }
    back.deinit();

    return true;
}
