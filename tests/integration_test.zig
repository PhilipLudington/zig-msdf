//! Integration tests for zig-msdf.
//!
//! These tests verify the complete MSDF generation pipeline by constructing
//! shapes programmatically and generating MSDF textures from them.

const std = @import("std");
const msdf = @import("msdf");
const zig_compat = @import("zig_compat");

const Vec2 = msdf.math.Vec2;
const EdgeSegment = msdf.edge.EdgeSegment;
const LinearSegment = msdf.edge.LinearSegment;
const QuadraticSegment = msdf.edge.QuadraticSegment;
const Contour = msdf.contour.Contour;
const Shape = msdf.contour.Shape;

// ============================================================================
// Shape Construction Tests
// ============================================================================

test "build simple square shape" {
    const allocator = std.testing.allocator;

    // Create edges
    var edges = try allocator.alloc(EdgeSegment, 4);
    edges[0] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 0), Vec2.init(100, 0)) };
    edges[1] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(100, 0), Vec2.init(100, 100)) };
    edges[2] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(100, 100), Vec2.init(0, 100)) };
    edges[3] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 100), Vec2.init(0, 0)) };

    // Create contour
    var contours = try allocator.alloc(Contour, 1);
    contours[0] = Contour.fromEdges(allocator, edges);

    var shape = Shape.fromContours(allocator, contours);
    defer shape.deinit();

    // Verify shape properties
    try std.testing.expectEqual(@as(usize, 4), shape.edgeCount());
    try std.testing.expect(!shape.isEmpty());

    // Verify bounds
    const bounds = shape.bounds();
    try std.testing.expectApproxEqAbs(@as(f64, 0), bounds.min.x, 1e-10);
    try std.testing.expectApproxEqAbs(@as(f64, 0), bounds.min.y, 1e-10);
    try std.testing.expectApproxEqAbs(@as(f64, 100), bounds.max.x, 1e-10);
    try std.testing.expectApproxEqAbs(@as(f64, 100), bounds.max.y, 1e-10);
}

test "build shape with quadratic curve" {
    const allocator = std.testing.allocator;

    // Create a contour with a quadratic curve (like an arch)
    var edges = try allocator.alloc(EdgeSegment, 3);
    edges[0] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 0), Vec2.init(100, 0)) };
    edges[1] = EdgeSegment{
        .quadratic = QuadraticSegment.init(
            Vec2.init(100, 0),
            Vec2.init(100, 100), // control point
            Vec2.init(50, 100),
        ),
    };
    edges[2] = EdgeSegment{
        .quadratic = QuadraticSegment.init(
            Vec2.init(50, 100),
            Vec2.init(0, 100), // control point
            Vec2.init(0, 0),
        ),
    };

    var contours = try allocator.alloc(Contour, 1);
    contours[0] = Contour.fromEdges(allocator, edges);

    var shape = Shape.fromContours(allocator, contours);
    defer shape.deinit();

    // Verify shape has 3 edges
    try std.testing.expectEqual(@as(usize, 3), shape.edgeCount());

    // Verify contour is closed
    try std.testing.expect(shape.contours[0].isClosed());
}

// ============================================================================
// MSDF Generation Pipeline Tests
// ============================================================================

test "generateMsdf produces correct dimensions" {
    const allocator = std.testing.allocator;

    // Create a simple shape
    var edges = try allocator.alloc(EdgeSegment, 4);
    edges[0] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 0), Vec2.init(100, 0)) };
    edges[1] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(100, 0), Vec2.init(100, 100)) };
    edges[2] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(100, 100), Vec2.init(0, 100)) };
    edges[3] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 100), Vec2.init(0, 0)) };

    var contours = try allocator.alloc(Contour, 1);
    contours[0] = Contour.fromEdges(allocator, edges);

    var shape = Shape.fromContours(allocator, contours);
    defer shape.deinit();

    // Apply edge coloring
    msdf.coloring.colorEdgesSimple(&shape);

    // Calculate transform
    const bounds = shape.bounds();
    const transform = msdf.generate.calculateTransform(bounds, 64, 64, 4);

    // Generate MSDF
    var bitmap = try msdf.generate.generateMsdf(allocator, shape, 64, 64, 8.0, transform, .{});
    defer bitmap.deinit();

    // Verify output dimensions
    try std.testing.expectEqual(@as(u32, 64), bitmap.width);
    try std.testing.expectEqual(@as(u32, 64), bitmap.height);

    // Verify pixel count (RGB8 = 3 bytes per pixel)
    try std.testing.expectEqual(@as(usize, 64 * 64 * 3), bitmap.pixels.len);
}

test "generateMsdf with empty shape returns valid bitmap" {
    const allocator = std.testing.allocator;

    // Empty shape
    var shape = Shape.init(allocator);
    defer shape.deinit();

    // Generate MSDF for empty shape
    const transform = msdf.generate.Transform{
        .scale = 1.0,
        .translate = Vec2.zero,
    };

    var bitmap = try msdf.generate.generateMsdf(allocator, shape, 32, 32, 4.0, transform, .{});
    defer bitmap.deinit();

    // Should still produce valid output
    try std.testing.expectEqual(@as(u32, 32), bitmap.width);
    try std.testing.expectEqual(@as(u32, 32), bitmap.height);
}

test "edge coloring assigns colors to edges" {
    const allocator = std.testing.allocator;

    // Create a square with corners
    var edges = try allocator.alloc(EdgeSegment, 4);
    edges[0] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 0), Vec2.init(100, 0)) };
    edges[1] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(100, 0), Vec2.init(100, 100)) };
    edges[2] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(100, 100), Vec2.init(0, 100)) };
    edges[3] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 100), Vec2.init(0, 0)) };

    var contours = try allocator.alloc(Contour, 1);
    contours[0] = Contour.fromEdges(allocator, edges);

    var shape = Shape.fromContours(allocator, contours);
    defer shape.deinit();

    // Apply edge coloring
    msdf.coloring.colorEdgesSimple(&shape);

    // Verify that edges are colored (not black)
    for (shape.contours[0].edges) |edge| {
        const color = edge.getColor();
        try std.testing.expect(color != .black);
    }

    // Verify that we have at least 2 different colors used (for corners)
    var has_cyan = false;
    var has_magenta = false;
    var has_yellow = false;
    var has_white = false;

    for (shape.contours[0].edges) |edge| {
        switch (edge.getColor()) {
            .cyan => has_cyan = true,
            .magenta => has_magenta = true,
            .yellow => has_yellow = true,
            .white => has_white = true,
            else => {},
        }
    }

    // Should have multiple colors for proper MSDF corner handling
    const color_count = @as(u8, @intFromBool(has_cyan)) +
        @as(u8, @intFromBool(has_magenta)) +
        @as(u8, @intFromBool(has_yellow)) +
        @as(u8, @intFromBool(has_white));
    try std.testing.expect(color_count >= 2);
}

// ============================================================================
// Transform Calculation Tests
// ============================================================================

test "calculateTransform centers shape in output" {
    // Create bounds for a 100x100 shape at origin
    const bounds = msdf.math.Bounds.init(0, 0, 100, 100);

    // Calculate transform for 64x64 output with 4px padding
    const transform = msdf.generate.calculateTransform(bounds, 64, 64, 4);

    // Available space = 64 - 2*4 = 56x56
    // Shape is 100x100, so scale = 56/100 = 0.56
    try std.testing.expectApproxEqAbs(@as(f64, 0.56), transform.scale, 0.01);
}

test "calculateTransform handles non-square shapes" {
    // Create bounds for a 200x100 shape (wider than tall)
    const bounds = msdf.math.Bounds.init(0, 0, 200, 100);

    // Calculate transform for 64x64 output with 4px padding
    const transform = msdf.generate.calculateTransform(bounds, 64, 64, 4);

    // Available space = 56x56, width-limited: scale = min(56/200, 56/100) = 0.28
    try std.testing.expectApproxEqAbs(@as(f64, 0.28), transform.scale, 0.01);
}

// ============================================================================
// Distance Calculation Tests
// ============================================================================

test "computeWinding for point inside square" {
    const allocator = std.testing.allocator;

    // Create a CCW square
    var edges = try allocator.alloc(EdgeSegment, 4);
    edges[0] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 0), Vec2.init(100, 0)) };
    edges[1] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(100, 0), Vec2.init(100, 100)) };
    edges[2] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(100, 100), Vec2.init(0, 100)) };
    edges[3] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 100), Vec2.init(0, 0)) };

    var contours = try allocator.alloc(Contour, 1);
    contours[0] = Contour.fromEdges(allocator, edges);

    var shape = Shape.fromContours(allocator, contours);
    defer shape.deinit();

    // Point inside should have positive winding
    const winding_inside = msdf.generate.computeWinding(shape, Vec2.init(50, 50));
    try std.testing.expect(winding_inside != 0);

    // Point outside should have zero winding
    const winding_outside = msdf.generate.computeWinding(shape, Vec2.init(150, 50));
    try std.testing.expectEqual(@as(i32, 0), winding_outside);
}

// ============================================================================
// Pixel Value Tests
// ============================================================================

test "distanceToPixel maps correctly" {
    // Distance of 0 (on boundary) should map to ~127-128 (0.5 * 255 = 127.5)
    const on_boundary = msdf.generate.distanceToPixel(0, 8.0);
    try std.testing.expectEqual(@as(u8, 127), on_boundary);

    // Positive distance (outside) should map to < 127 (darker)
    const outside = msdf.generate.distanceToPixel(4.0, 8.0);
    try std.testing.expect(outside < 127);

    // Negative distance (inside) should map to > 127 (brighter)
    const inside = msdf.generate.distanceToPixel(-4.0, 8.0);
    try std.testing.expect(inside > 127);
}

// ============================================================================
// Full Pipeline Test
// ============================================================================

test "full pipeline: shape to colored MSDF" {
    const allocator = std.testing.allocator;

    // Create a letter "L" shape
    var edges = try allocator.alloc(EdgeSegment, 6);
    edges[0] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 0), Vec2.init(50, 0)) }; // bottom
    edges[1] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(50, 0), Vec2.init(50, 30)) }; // right lower
    edges[2] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(50, 30), Vec2.init(20, 30)) }; // inner horizontal
    edges[3] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(20, 30), Vec2.init(20, 100)) }; // inner vertical
    edges[4] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(20, 100), Vec2.init(0, 100)) }; // top
    edges[5] = EdgeSegment{ .linear = LinearSegment.init(Vec2.init(0, 100), Vec2.init(0, 0)) }; // left

    var contours = try allocator.alloc(Contour, 1);
    contours[0] = Contour.fromEdges(allocator, edges);

    var shape = Shape.fromContours(allocator, contours);
    defer shape.deinit();

    // Verify shape is closed
    try std.testing.expect(shape.contours[0].isClosed());

    // Apply edge coloring
    msdf.coloring.colorEdgesSimple(&shape);

    // Verify edges got colored
    for (shape.contours[0].edges) |edge| {
        const color = edge.getColor();
        // Should be colored (not black)
        try std.testing.expect(color != .black);
    }

    // Calculate transform
    const bounds = shape.bounds();
    const transform = msdf.generate.calculateTransform(bounds, 64, 64, 4);

    // Generate MSDF
    var bitmap = try msdf.generate.generateMsdf(allocator, shape, 64, 64, 8.0, transform, .{});
    defer bitmap.deinit();

    // Verify output
    try std.testing.expectEqual(@as(u32, 64), bitmap.width);
    try std.testing.expectEqual(@as(u32, 64), bitmap.height);

    // Verify we have some variation in pixel values (not all same color)
    var min_r: u8 = 255;
    var max_r: u8 = 0;
    var i: usize = 0;
    while (i < bitmap.pixels.len) : (i += 3) {
        min_r = @min(min_r, bitmap.pixels[i]);
        max_r = @max(max_r, bitmap.pixels[i]);
    }
    // Should have variation in pixel values
    try std.testing.expect(max_r > min_r);
}

// ============================================================================
// Font Loading Tests
// ============================================================================

test "Font.fromFile loads every byte of the file" {
    const allocator = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();

    const path = try std.fmt.allocPrint(allocator, ".zig-cache/tmp/{s}/font.ttf", .{tmp.sub_path});
    defer allocator.free(path);

    // A TrueType table directory that lists no tables, then two bytes of data.
    const font_bytes = [_]u8{ 0, 1, 0, 0 } ++ [_]u8{0} ** 8 ++ [_]u8{ 0xAB, 0xCD };
    {
        const file = try zig_compat.createFile(path);
        defer file.close();
        try file.writeAll(&font_bytes);
    }

    var font = try msdf.Font.fromFile(allocator, path);
    defer font.deinit();
    try std.testing.expectEqualSlices(u8, &font_bytes, font.data);
}

test "Font.fromFile reports a missing file" {
    try std.testing.expectError(
        error.FileNotFound,
        msdf.Font.fromFile(std.testing.allocator, ".zig-cache/no-such-font.ttf"),
    );
}

test "Font.fromFile refuses a file that never ends" {
    if (@import("builtin").os.tag == .windows) return error.SkipZigTest;

    // A buffer this small turns a read without a limit into OutOfMemory.
    var buffer: [64 * 1024]u8 = undefined;
    var fixed = std.heap.FixedBufferAllocator.init(&buffer);
    try std.testing.expectError(
        error.InvalidFontData,
        msdf.Font.fromFile(fixed.allocator(), "/dev/zero"),
    );
}

// ============================================================================
// Malformed Glyph Tests
// ============================================================================

/// Parse a simple glyph whose outlines end at `end_points`. Every point is
/// on-curve at (0, 0). Caller owns the returned shape.
fn parseGlyphWithEndPoints(comptime end_points: []const u8) !Shape {
    const header_size = 10;
    const on_curve_same_position = 0x31;

    comptime var glyph: []const u8 = &([_]u8{ 0, end_points.len } ++ [_]u8{0} ** (header_size - 2));
    inline for (end_points) |end_point| glyph = glyph ++ [_]u8{ 0, end_point };
    glyph = glyph ++ [_]u8{ 0, 0 }; // No instructions
    glyph = glyph ++ [_]u8{on_curve_same_position} ** (@as(usize, end_points[end_points.len - 1]) + 1);
    if (glyph.len % 2 != 0) glyph = glyph ++ [_]u8{0};

    // Short loca table for one glyph: start and end, each divided by two.
    const loca = [_]u8{ 0, 0, 0, glyph.len / 2 };
    const data = loca ++ glyph[0..glyph.len].*;
    return msdf.glyf.parseGlyph(std.testing.allocator, &data, 0, loca.len, 0, 1, false);
}

test "parseGlyph refuses an outline end point above the final one" {
    try std.testing.expectError(error.InvalidFontData, parseGlyphWithEndPoints(&.{ 5, 0 }));
}

test "parseGlyph refuses an outline end point below the one before it" {
    // Every end point fits in the 8 points, but the second outline would end
    // before it starts.
    try std.testing.expectError(error.InvalidFontData, parseGlyphWithEndPoints(&.{ 5, 3, 7 }));
}

test "parseGlyph refuses two equal outline end points" {
    try std.testing.expectError(error.InvalidFontData, parseGlyphWithEndPoints(&.{ 0, 0 }));
}

test "parseGlyph loads outlines whose end points each rise by one" {
    var shape = try parseGlyphWithEndPoints(&.{ 0, 1, 2 });
    defer shape.deinit();
    try std.testing.expectEqual(@as(usize, 3), shape.contours.len);
}

/// A glyph in a made-up font.
const TestGlyph = union(enum) {
    /// One outline of this many points, every one on-curve at (0, 0).
    points: u32,
    /// A glyph built from the glyphs with these indexes.
    parts: []const u8,
};

/// Parse the last of `glyphs` from a font made of them. Caller owns the
/// returned shape.
fn parseLastTestGlyph(allocator: std.mem.Allocator, glyphs: []const TestGlyph) !Shape {
    const args_are_xy_values = 0x02;
    const more_components = 0x20;
    // On-curve, same position as the point before, and a repeat count follows.
    const repeated_point = 0x39;
    const max_points_per_flag = 256;

    // The font itself does not count towards what `allocator` measures.
    const font_allocator = std.testing.allocator;
    var loca: std.ArrayListUnmanaged(u8) = .empty;
    defer loca.deinit(font_allocator);
    var glyf: std.ArrayListUnmanaged(u8) = .empty;
    defer glyf.deinit(font_allocator);

    // Short loca table: where each glyph starts, divided by two, then the end.
    try loca.appendSlice(font_allocator, &.{ 0, 0 });
    for (glyphs) |glyph| {
        switch (glyph) {
            .points => |num_points| {
                const end_point: u16 = @intCast(num_points - 1);
                try glyf.appendSlice(font_allocator, &([_]u8{ 0, 1 } ++ [_]u8{0} ** 8));
                try glyf.appendSlice(font_allocator, &.{ @intCast(end_point >> 8), @truncate(end_point), 0, 0 });
                var points_left = num_points;
                while (points_left > 0) {
                    const count = @min(points_left, max_points_per_flag);
                    try glyf.appendSlice(font_allocator, &.{ repeated_point, @intCast(count - 1) });
                    points_left -= count;
                }
            },
            .parts => |parts| {
                try glyf.appendSlice(font_allocator, &([_]u8{ 0xFF, 0xFF } ++ [_]u8{0} ** 8));
                for (parts, 1..) |part, count| {
                    const flags: u8 = if (count < parts.len) args_are_xy_values | more_components else args_are_xy_values;
                    try glyf.appendSlice(font_allocator, &.{ 0, flags, 0, part, 0, 0 });
                }
            },
        }
        const end: u16 = @intCast(glyf.items.len / 2);
        try loca.appendSlice(font_allocator, &.{ @intCast(end >> 8), @truncate(end) });
    }

    const glyf_offset = loca.items.len;
    try loca.appendSlice(font_allocator, glyf.items);
    const num_glyphs: u16 = @intCast(glyphs.len);
    return msdf.glyf.parseGlyph(allocator, loca.items, 0, glyf_offset, num_glyphs - 1, num_glyphs, false);
}

/// Parse the last of `glyph_parts` from a font made of these glyphs. Each entry
/// lists the glyphs that one is built from, and an empty entry is a glyph with
/// one outline of one point. Caller owns the returned shape.
fn parseLastGlyph(glyph_parts: []const []const u8) !Shape {
    const allocator = std.testing.allocator;
    const glyphs = try allocator.alloc(TestGlyph, glyph_parts.len);
    defer allocator.free(glyphs);
    for (glyphs, glyph_parts) |*glyph, parts| {
        glyph.* = if (parts.len == 0) .{ .points = 1 } else .{ .parts = parts };
    }
    return parseLastTestGlyph(allocator, glyphs);
}

/// The most parts one glyph may be built from, counted at every level.
const max_glyph_parts = 256;

test "parseGlyph refuses a glyph that includes itself" {
    try std.testing.expectError(error.InvalidFontData, parseLastGlyph(&.{&.{0}}));
}

test "parseGlyph refuses a glyph that includes itself through another glyph" {
    try std.testing.expectError(error.InvalidFontData, parseLastGlyph(&.{ &.{1}, &.{0} }));
}

test "parseGlyph refuses a chain of glyphs that doubles past the part limit" {
    // Each glyph includes the one before it twice, so the last has
    // 2 + 4 + ... + 256 = 510 parts, though no glyph names more than two.
    // Kept short: without a limit, every further glyph doubles the work.
    try std.testing.expectError(error.InvalidFontData, parseLastGlyph(&.{
        &.{},
        &.{ 0, 0 },
        &.{ 1, 1 },
        &.{ 2, 2 },
        &.{ 3, 3 },
        &.{ 4, 4 },
        &.{ 5, 5 },
        &.{ 6, 6 },
        &.{ 7, 7 },
    }));
}

test "parseGlyph refuses a glyph with one part more than the limit" {
    const parts = [_]u8{0} ** (max_glyph_parts + 1);
    try std.testing.expectError(error.InvalidFontData, parseLastGlyph(&.{ &.{}, &parts }));
}

test "parseGlyph loads a glyph with as many parts as the limit" {
    const parts = [_]u8{0} ** max_glyph_parts;
    var shape = try parseLastGlyph(&.{ &.{}, &parts });
    defer shape.deinit();
    try std.testing.expectEqual(@as(usize, max_glyph_parts), shape.contours.len);
}

test "parseGlyph loads a glyph built from other built glyphs" {
    var shape = try parseLastGlyph(&.{ &.{}, &.{ 0, 0 }, &.{ 1, 0, 1 } });
    defer shape.deinit();
    try std.testing.expectEqual(@as(usize, 5), shape.contours.len);
}

/// The most levels of parts inside parts that one glyph may have.
const max_part_levels = 16;

/// Parse a glyph whose one part has one part, and so on for `levels` levels.
/// Caller owns the returned shape.
fn parseNestedGlyph(comptime levels: u8) !Shape {
    var indexes: [levels]u8 = undefined;
    var glyph_parts: [levels + 1][]const u8 = undefined;
    glyph_parts[0] = &.{};
    for (0..levels) |i| {
        indexes[i] = @intCast(i);
        glyph_parts[i + 1] = indexes[i..][0..1];
    }
    return parseLastGlyph(&glyph_parts);
}

test "parseGlyph refuses parts nested one level deeper than the limit" {
    try std.testing.expectError(error.InvalidFontData, parseNestedGlyph(max_part_levels + 1));
}

test "parseGlyph loads parts nested as deep as the limit" {
    var shape = try parseNestedGlyph(max_part_levels);
    defer shape.deinit();
    try std.testing.expectEqual(@as(usize, 1), shape.contours.len);
}

test "parseGlyph refuses a glyph that includes itself on a small thread stack" {
    const Worker = struct {
        fn run(result: *anyerror!void) void {
            var shape = parseLastGlyph(&.{&.{0}}) catch |err| {
                result.* = err;
                return;
            };
            shape.deinit();
        }
    };
    var result: anyerror!void = {};
    // 512 KB is what macOS gives a thread unless the program asks for more.
    const thread = try std.Thread.spawn(.{ .stack_size = 512 * 1024 }, Worker.run, .{&result});
    thread.join();
    try std.testing.expectError(error.InvalidFontData, result);
}

/// The most outline points one glyph may have, counted over all its parts. It is
/// also the most points a glyph without parts can have.
const max_glyph_points = 65536;

/// Expect `InvalidFontData`, freeing the shape if the glyph loads after all.
fn expectRefused(result: anyerror!Shape) !void {
    if (result) |loaded| {
        var shape = loaded;
        shape.deinit();
        return error.TestExpectedError;
    } else |err| {
        try std.testing.expectEqual(error.InvalidFontData, err);
    }
}

fn expectEdgeCount(expected: usize, shape: Shape) !void {
    var edge_count: usize = 0;
    for (shape.contours) |contour| edge_count += contour.edges.len;
    try std.testing.expectEqual(expected, edge_count);
}

test "parseGlyph refuses a tiny font that names a huge glyph 256 times" {
    // The 2,078 bytes of Bug ZM-TJ4K: glyph 0 has 65,536 points, stored as
    // repeated flags, and glyph 1 is built from 256 copies of glyph 0.
    var data = [_]u8{0} ** 2078;
    const glyph_starts = [_]u16{ 0, 263, 1036 };
    for (glyph_starts, 0..) |start, i| std.mem.writeInt(u16, data[i * 2 ..][0..2], start, .big);
    data[7] = 1;
    @memset(data[16..18], 0xFF);
    for (0..256) |i| data[20 + i * 2 ..][0..2].* = .{ 0x39, 0xFF };
    @memset(data[532..534], 0xFF);
    for (0..256) |i| data[543 + i * 6] = if (i < 255) 0x22 else 0x02;

    try expectRefused(msdf.glyf.parseGlyph(std.testing.allocator, &data, 0, 6, 1, 2, false));
}

test "parseGlyph uses no more memory to refuse 256 huge parts than to refuse two" {
    const glyph: TestGlyph = .{ .points = max_glyph_points };

    var two = std.testing.FailingAllocator.init(std.testing.allocator, .{});
    try expectRefused(parseLastTestGlyph(two.allocator(), &.{ glyph, .{ .parts = &.{ 0, 0 } } }));

    const parts = [_]u8{0} ** max_glyph_parts;
    var many = std.testing.FailingAllocator.init(std.testing.allocator, .{});
    try expectRefused(parseLastTestGlyph(many.allocator(), &.{ glyph, .{ .parts = &parts } }));

    // Every byte ever asked for, including bytes freed since.
    try std.testing.expectEqual(two.allocated_bytes, many.allocated_bytes);
}

test "parseGlyph refuses parts with one point more in all than the limit" {
    try expectRefused(parseLastTestGlyph(std.testing.allocator, &.{
        .{ .points = max_glyph_points - 1 },
        .{ .points = 2 },
        .{ .parts = &.{ 0, 1 } },
    }));
}

test "parseGlyph loads parts with as many points in all as the limit" {
    var shape = try parseLastTestGlyph(std.testing.allocator, &.{
        .{ .points = max_glyph_points - 1 },
        .{ .points = 1 },
        .{ .parts = &.{ 0, 1 } },
    });
    defer shape.deinit();
    try expectEdgeCount(max_glyph_points, shape);
}

test "parseGlyph loads a glyph without parts that has the most points it can" {
    var shape = try parseLastTestGlyph(std.testing.allocator, &.{.{ .points = max_glyph_points }});
    defer shape.deinit();
    try expectEdgeCount(max_glyph_points, shape);
}

test "parseGlyph counts points at every level of parts" {
    // Glyph 1 has 40,000 points through its part. Glyph 2 adds another 40,000.
    try expectRefused(parseLastTestGlyph(std.testing.allocator, &.{
        .{ .points = 40000 },
        .{ .parts = &.{0} },
        .{ .parts = &.{ 1, 0 } },
    }));
}
