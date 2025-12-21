// Test root for `zig build test`.
// Import modules here to ensure their `test` blocks are discovered.

test "module test discovery" {
    _ = @import("render/CpuRenderEngine.zig");
}
