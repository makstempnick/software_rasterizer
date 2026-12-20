//! Represents a 3D software renderer.
//! `.init()` to instantiate.

const root = @import("root.zig");

const std = root.std;
const zm = root.zm;
const utils = root.utils;
const math = root.math;

const Allocator = std.mem.Allocator;

const Vec = zm.Vec;
const Mat = zm.Mat;
const Quat = zm.Quat;

const Line = math.Line;
const Plane = math.Plane;
const WorldTriangle = math.WorldTriangle;
const ScreenTriangle = math.ScreenTriangle;

const RenderError = root.RenderError;

const Data = root.RendererData;
const Internal = root.RendererInternal;

const Self = @This();

/// Renderer data.
data: Data,

/// Internal data used by the Renderer.
/// You should not modify this unless you know what you're doing.
internal: Internal,

pub const default = Self{
    .data = .default,
    .internal = .default,
};

pub fn init(data: Data) !Self {
    var instance = Self{
        .data = data,
        .internal = .default,
    };

    instance.internal.is_init = true;
    return instance;
}
pub fn deinit(self: *Self) void {
    self.internal.is_init = false;
}
pub fn draw(self: *Self, io: std.Io, gpa: Allocator) RenderError!void {
    try self.check();

    self.internal.vertex_buf.clearRetainingCapacity();
    self.internal.tex_coord_buf.clearRetainingCapacity();
    self.internal.index_buf.clearRetainingCapacity();

    self.internal.vertex_buf.appendSlice(gpa, self.data.vertices) catch return RenderError.MemoryError;
    self.internal.tex_coord_buf.appendSlice(gpa, self.data.tex_coords) catch return RenderError.MemoryError;
    self.internal.index_buf.appendSlice(gpa, self.data.indices) catch return RenderError.MemoryError;

    var group = std.Io.Group.init;

    for (self.internal.vertex_buf.items) |*vert|
        vert.* = zm.mul(vert.*, self.data.mvp);

    for (0..self.data.indices.len / 3) |i| {
        const ind0 = self.internal.index_buf.items[3 * i];
        const ind1 = self.internal.index_buf.items[3 * i + 1];
        const ind2 = self.internal.index_buf.items[3 * i + 2];

        const v0 = self.internal.vertex_buf.items[ind0];
        const v1 = self.internal.vertex_buf.items[ind1];
        const v2 = self.internal.vertex_buf.items[ind2];

        const tri = WorldTriangle{ v0, v1, v2 };

        var tex: WorldTriangle = undefined;

        if (self.data.tex_coords.len > ind2) {
            tex[0] = self.internal.tex_coord_buf.items[ind0];
            tex[1] = self.internal.tex_coord_buf.items[ind1];
            tex[2] = self.internal.tex_coord_buf.items[ind2];
        }

        group.async(io, processTriangle, .{ self, tri, tex });
    }

    group.await(io) catch return RenderError.ThreadFail;
}
fn check(self: *const Self) RenderError!void {
    if (!self.internal.is_init)
        return RenderError.NotInit;

    if (self.data.surface == null and self.data.depth_buf == null)
        return RenderError.NoOutput;

    if (self.data.vertices.len == 0)
        return RenderError.NoVertices;

    if (self.data.indices.len == 0)
        return RenderError.NoIndices;

    if (self.data.surface != null and self.data.texture != null and self.data.sampler == null)
        return RenderError.NoSampler;

    if (self.data.surface) |surface|
        if (self.data.depth_buf) |depth|
            if (surface.width != depth.width or surface.height != depth.height)
                return RenderError.IncorrectDepthBufSize;
}
fn processTriangle(self: *Self, tri: WorldTriangle, tex: WorldTriangle) void {
    // std.debug.print("\n", .{});
    // std.debug.print("norm 0: {};\n", .{math.getTriangleNormal(tri)[2]});

    var tri_0: [2]WorldTriangle = undefined;
    var tex_0: [2]WorldTriangle = undefined;
    const n0 = math.clipTriangle(tri, tex, 2, 1, &tri_0, &tex_0);

    for (0..n0) |j| {
        // std.debug.print("norm 1: {};\n", .{math.getTriangleNormal(tri_0[j])[2]});

        var tri_1: [2]WorldTriangle = undefined;
        var tex_1: [2]WorldTriangle = undefined;
        const n1 = math.clipTriangle(tri_0[j], tex_0[j], 2, -1, &tri_1, &tex_1);

        for (0..n1) |k| {
            // std.debug.print("norm 2: {};\n", .{math.getTriangleNormal(tri_1[k])[2]});

            var tri_2: [2]WorldTriangle = undefined;
            var tex_2: [2]WorldTriangle = undefined;

            const n2 = math.clipTriangle(tri_1[k], tex_1[k], 0, 1, &tri_2, &tex_2);

            for (0..n2) |l| {
                // std.debug.print("norm 3: {};\n", .{math.getTriangleNormal(tri_2[l])[2]});

                var tri_3: [2]WorldTriangle = undefined;
                var tex_3: [2]WorldTriangle = undefined;
                const n3 = math.clipTriangle(tri_2[l], tex_2[l], 0, -1, &tri_3, &tex_3);

                for (0..n3) |m| {
                    // std.debug.print("norm 4: {};\n", .{math.getTriangleNormal(tri_3[m])[2]});
                    var tri_4: [2]WorldTriangle = undefined;
                    var tex_4: [2]WorldTriangle = undefined;
                    const n4 = math.clipTriangle(tri_3[m], tex_3[m], 1, 1, &tri_4, &tex_4);

                    for (0..n4) |n| {
                        // std.debug.print("norm 5: {};\n", .{math.getTriangleNormal(tri_4[n])[2]});
                        var tri_5: [2]WorldTriangle = undefined;
                        var tex_5: [2]WorldTriangle = undefined;
                        const n5 = math.clipTriangle(tri_4[n], tex_4[n], 1, -1, &tri_5, &tex_5);

                        for (0..n5) |o| {
                            // std.debug.print("norm 6: {};\n", .{math.getTriangleNormal(tri_5[o])[2]});

                            for (0..3) |x| {
                                tex_5[o][x][0] /= tri_5[o][x][3];
                                tex_5[o][x][1] /= tri_5[o][x][3];
                                tex_5[o][x][3] = 1 / tri_5[o][x][3];
                            }

                            tri_5[o] = math.screenProjTri(tri_5[o]);

                            // last commit was over a month ago ay hola hola :chociaż:
                            // that one vibecoder who follows me on github gon think i'm slacking ong....

                            if (!math.isTriangleCulled(tri_5[o], self.data.cull_mode))
                                self.drawTriangle(tri_5[o], tex_5[o]);
                        }
                    }
                }
            }
        }
    }
}
pub fn drawTriangle(self: *Self, tri: WorldTriangle, tex: WorldTriangle) void {
    const width = if (self.data.surface) |surface|
        surface.width
    else
        self.data.depth_buf.?.width;

    const height = if (self.data.surface) |surface|
        surface.height
    else
        self.data.depth_buf.?.height;

    var x0: usize = @trunc(@as(f32, @floatFromInt(width)) * tri[0][0]);
    var y0 = height - @as(usize, @trunc((@as(f32, @floatFromInt(height)) * tri[0][1])));

    var x1: usize = @trunc(@as(f32, @floatFromInt(width)) * tri[1][0]);
    var y1 = height - @as(usize, @trunc((@as(f32, @floatFromInt(height)) * tri[1][1])));

    var x2: usize = @trunc(@as(f32, @floatFromInt(width)) * tri[2][0]);
    var y2 = height - @as(usize, @trunc((@as(f32, @floatFromInt(height)) * tri[2][1])));

    var _u0 = tex[0][0];
    var _v0 = tex[0][1];
    var _w0 = tex[0][3];

    var _u1 = tex[1][0];
    var _v1 = tex[1][1];
    var _w1 = tex[1][3];

    var _u2 = tex[2][0];
    var _v2 = tex[2][1];
    var _w2 = tex[2][3];

    if (y0 > y1) {
        std.mem.swap(usize, &x0, &x1);
        std.mem.swap(usize, &y0, &y1);

        std.mem.swap(f32, &_u0, &_u1);
        std.mem.swap(f32, &_v0, &_v1);
        std.mem.swap(f32, &_w0, &_w1);
    }

    if (y0 > y2) {
        std.mem.swap(usize, &x0, &x2);
        std.mem.swap(usize, &y0, &y2);

        std.mem.swap(f32, &_u0, &_u2);
        std.mem.swap(f32, &_v0, &_v2);
        std.mem.swap(f32, &_w0, &_w2);
    }

    if (y1 > y2) {
        std.mem.swap(usize, &x1, &x2);
        std.mem.swap(usize, &y1, &y2);

        std.mem.swap(f32, &_u1, &_u2);
        std.mem.swap(f32, &_v1, &_v2);
        std.mem.swap(f32, &_w1, &_w2);
    }

    const dx0 = @as(i32, @intCast(x1)) - @as(i32, @intCast(x0));
    const dy0 = y1 - y0;

    const dx1 = @as(i32, @intCast(x2)) - @as(i32, @intCast(x0));
    const dy1 = y2 - y0;

    const dx2 = @as(i32, @intCast(x2)) - @as(i32, @intCast(x1));
    const dy2 = y2 - y1;

    const du0 = _u1 - _u0;
    const dv0 = _v1 - _v0;
    const dw0 = _w1 - _w0;

    const du1 = _u2 - _u0;
    const dv1 = _v2 - _v0;
    const dw1 = _w2 - _w0;

    const du2 = _u2 - _u1;
    const dv2 = _v2 - _v1;
    const dw2 = _w2 - _w1;

    var step_x0: f32 = 0;
    var step_x1: f32 = 0;

    var step_u0: f32 = 0;
    var step_v0: f32 = 0;
    var step_w0: f32 = 0;

    var step_u1: f32 = 0;
    var step_v1: f32 = 0;
    var step_w1: f32 = 0;

    const dy0_f = @as(f32, @floatFromInt(dy0));
    const dy1_f = @as(f32, @floatFromInt(dy1));
    const dy2_f = @as(f32, @floatFromInt(dy2));

    if (dy0 != 0) {
        step_x0 = @as(f32, @floatFromInt(dx0)) / dy0_f;

        step_u0 = du0 / dy0_f;
        step_v0 = dv0 / dy0_f;
        step_w0 = dw0 / dy0_f;
    }

    if (dy1 != 0) {
        step_x1 = @as(f32, @floatFromInt(dx1)) / dy1_f;

        step_u1 = du1 / dy1_f;
        step_v1 = dv1 / dy1_f;
        step_w1 = dw1 / dy1_f;
    }

    var flipped = false;

    for (y0..y2) |y| {
        if (y >= y1 and !flipped) {
            step_x0 = 0;

            step_u0 = 0;
            step_v0 = 0;
            step_w0 = 0;

            if (dy2 != 0) {
                step_x0 = @as(f32, @floatFromInt(dx2)) / dy2_f;

                step_u0 = du2 / dy2_f;
                step_v0 = dv2 / dy2_f;
                step_w0 = dw2 / dy2_f;
            }

            flipped = true;
        }

        const diff_y0: f32 = if (y >= y1)
            @floatFromInt(y - y1)
        else
            @floatFromInt(y - y0);

        const diff_y1: f32 = @floatFromInt(y - y0);

        var ax: usize = if (y >= y1)
            @trunc(@as(f32, @floatFromInt(x1)) + diff_y0 * step_x0)
        else
            @trunc(@as(f32, @floatFromInt(x0)) + diff_y0 * step_x0);

        var bx: usize = @trunc(@as(f32, @floatFromInt(x0)) + diff_y1 * step_x1);

        var tex_u0 = if (y >= y1)
            _u1 + diff_y0 * step_u0
        else
            _u0 + diff_y0 * step_u0;
        var tex_v0 = if (y >= y1)
            _v1 + diff_y0 * step_v0
        else
            _v0 + diff_y0 * step_v0;
        var tex_w0 = if (y >= y1)
            _w1 + diff_y0 * step_w0
        else
            _w0 + diff_y0 * step_w0;

        var tex_u1 = _u0 + diff_y1 * step_u1;
        var tex_v1 = _v0 + diff_y1 * step_v1;
        var tex_w1 = _w0 + diff_y1 * step_w1;

        if (ax > bx) {
            std.mem.swap(usize, &ax, &bx);

            std.mem.swap(f32, &tex_u0, &tex_u1);
            std.mem.swap(f32, &tex_v0, &tex_v1);
            std.mem.swap(f32, &tex_w0, &tex_w1);
        }

        var t: f32 = 0;
        const t_step = 1 / @as(f32, @floatFromInt(bx - ax));

        for (ax..bx) |x| {
            defer t += t_step;

            const tex_u = zm.lerpV(tex_u0, tex_u1, t);
            const tex_v = zm.lerpV(tex_v0, tex_v1, t);
            const tex_w = zm.lerpV(tex_w0, tex_w1, t);

            var success = false;
            while (!success) {
                success = true;

                const pixel = if (self.data.surface) |surface| surface.getPosPtr(x, y) else null;
                var old_pixel: [4]u8 = undefined;

                if (pixel) |a| {
                    for (0..4) |i|
                        old_pixel[i] = @atomicLoad(u8, a[i], .monotonic);
                }

                const depth = if (self.data.depth_buf) |buf| buf.getPosPtr(x, y) else null;

                if (depth) |a| {
                    const new = 1 / tex_w;
                    const old = @atomicRmw(f32, a, .Min, new, .monotonic);

                    if (old < new)
                        break;
                }

                if (pixel) |a| {
                    const color = if (self.data.texture) |texture|
                        self.data.sampler.?.sample(texture, tex_u, tex_v, tex_w)
                    else
                        .{ 255, 0, 255, 255 };

                    for (0..4) |i| {
                        if (@cmpxchgWeak(u8, a[i], old_pixel[i], color[i], .monotonic, .monotonic) != null) {
                            success = false;
                            break;
                        }
                    }
                }
            }
        }
    }

    // math.drawLine(.{ .value_type = u8, .chunk_size = 4 }, self.data.surface.?, .{ 255, 0, 0, 255 }, @intCast(x0), @intCast(y0), @intCast(x1), @intCast(y1));
    // math.drawLine(.{ .value_type = u8, .chunk_size = 4 }, self.data.surface.?, .{ 255, 0, 0, 255 }, @intCast(x1), @intCast(y1), @intCast(x2), @intCast(y2));
    // math.drawLine(.{ .value_type = u8, .chunk_size = 4 }, self.data.surface.?, .{ 255, 0, 0, 255 }, @intCast(x2), @intCast(y2), @intCast(x0), @intCast(y0));
}
