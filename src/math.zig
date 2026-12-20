const std = @import("std");
const root = @import("root.zig");
const zm = @import("zm");
const utils = @import("utils");

const Vec = zm.Vec;
const Mat = zm.Mat;

pub const quart_rot = half_rot / 2.0;
pub const half_rot = std.math.pi;
pub const full_rot = half_rot * 2.0;

pub const right = zm.f32x4(1, 0, 0, 0);
pub const up = zm.f32x4(0, 1, 0, 0);
pub const forward = zm.f32x4(0, 0, 1, 0);

pub const Line = [2]Vec;
pub const WorldTriangle = [3]Vec;
pub const ScreenTriangle = [3][2]usize;

pub const RGBA = [4]u8;

const Buffer = utils.Buffer;

pub fn lerpColor(a: RGBA, b: RGBA, t: f32) RGBA {
    const temp1 = zm.f32x4(@floatFromInt(a[0]), @floatFromInt(a[1]), @floatFromInt(a[2]), @floatFromInt(a[3]));
    const temp2 = zm.f32x4(@floatFromInt(b[0]), @floatFromInt(b[1]), @floatFromInt(b[2]), @floatFromInt(b[3]));
    const lerped = zm.lerp(temp1, temp2, t);

    return RGBA{ @trunc(lerped[0]), @trunc(lerped[1]), @trunc(lerped[2]), @trunc(lerped[3]) };
}

pub fn remRot(rot: f32) f32 {
    if (rot < 0)
        return full_rot - rot;

    if (rot > full_rot)
        return rot - full_rot;

    return rot;
}

pub fn getTriangleFlipped(tri: WorldTriangle) WorldTriangle {
    var new = tri;

    new[0] = tri[2];
    new[2] = tri[0];

    return new;
}
pub fn isTriangleCulled(tri: WorldTriangle, mode: root.CullMode) bool {
    return switch (mode) {
        .Back => getTriangleNormal(tri)[2] > 0,
        .Front => getTriangleNormal(tri)[2] < 0,
        .None => false,
    };
}
pub fn getTriangleMiddle(tri: WorldTriangle) Vec {
    return (tri[0] + tri[1] + tri[2]) / zm.f32x4s(3);
}
pub fn getTriangleNormal(tri: WorldTriangle) Vec {
    const u = tri[1] - tri[0];
    const v = tri[2] - tri[0];

    return zm.normalize3(zm.cross3(u, v));
}
pub fn getTriangleSizeApprox(tri: ScreenTriangle) usize {
    const x0: i32 = @intCast(tri[0][0]);
    const y0: i32 = @intCast(tri[0][1]);

    const x1: i32 = @intCast(tri[1][0]);
    const y1: i32 = @intCast(tri[1][1]);

    const x2: i32 = @intCast(tri[2][0]);
    const y2: i32 = @intCast(tri[2][1]);

    const ax: usize = @intCast(@abs(x0 - x1));
    const bx: usize = @intCast(@abs(x1 - x2));
    const cx: usize = @intCast(@abs(x2 - x0));

    const ay: usize = @intCast(@abs(y0 - y1));
    const by: usize = @intCast(@abs(y1 - y2));
    const cy: usize = @intCast(@abs(y2 - y0));

    const a = ax + ay;
    const b = bx + by;
    const c = cx + cy;

    return a + b + c;
}
pub fn screenProjTri(in: WorldTriangle) WorldTriangle {
    var new: WorldTriangle = undefined;

    for (0..3) |i| {
        new[i] = scaleVec(in[i]);

        new[i][0] += 1;
        new[i][0] /= 2;

        new[i][1] += 1;
        new[i][1] /= 2;

        new[i][2] += 1;
        new[i][2] /= 2;
    }

    return new;
}
pub fn scaleVec(in: Vec) Vec {
    if (in[3] == 0)
        return in;

    return in / zm.f32x4s(in[3]);
}

pub fn getDistRatio(a: Vec, b: Vec, comptime coord: usize, sign: f32) f32 {
    const d0 = a[coord] - a[3] * sign;
    const d1 = b[coord] - b[3] * sign;

    return d0 / (d0 - d1);
}

pub fn clipTriangle(in_tri: WorldTriangle, in_tex: WorldTriangle, comptime coord: usize, plane_sign: f32, out_tris: []WorldTriangle, out_texs: []WorldTriangle) usize {
    var inside_indices: [3]usize = undefined;
    var inside_count: usize = 0;

    var outside_indices: [3]usize = undefined;
    var outside_count: usize = 0;

    for (0..in_tri.len) |i| {
        const outside = (in_tri[i][coord] < -in_tri[i][3] and plane_sign < 0) or (in_tri[i][coord] > in_tri[i][3] and plane_sign > 0);

        if (outside) {
            outside_indices[outside_count] = i;
            outside_count += 1;
        } else {
            inside_indices[inside_count] = i;
            inside_count += 1;
        }
    }

    if (inside_count == 0)
        return 0;

    if (inside_count == 3) {
        out_tris[0] = in_tri;
        out_texs[0] = in_tex;
        return 1;
    }

    if (inside_count == 1) {
        const vert0 = in_tri[inside_indices[0]];
        const vert1 = in_tri[outside_indices[0]];
        const vert2 = in_tri[outside_indices[1]];

        const tex0 = in_tex[inside_indices[0]];
        const tex1 = in_tex[outside_indices[0]];
        const tex2 = in_tex[outside_indices[1]];

        const t0 = getDistRatio(vert0, vert1, coord, plane_sign);
        const t1 = getDistRatio(vert0, vert2, coord, plane_sign);

        out_tris[0][0] = vert0;
        out_tris[0][1] = zm.lerp(vert0, vert1, t0);
        out_tris[0][2] = zm.lerp(vert0, vert2, t1);

        out_texs[0][0] = tex0;
        out_texs[0][1] = zm.lerp(tex0, tex1, t0);
        out_texs[0][2] = zm.lerp(tex0, tex2, t1);

        if (std.math.sign(getTriangleNormal(out_tris[0])[2]) != std.math.sign(getTriangleNormal(in_tri)[2])) {
            out_tris[0] = getTriangleFlipped(out_tris[0]);
            out_texs[0] = getTriangleFlipped(out_texs[0]);
        }

        return 1;
    }

    if (inside_count == 2) {
        // so you were too tired to work on this
        // which is an excuse not to work on this
        // but basically HERE you need to check the order
        // and swap vert0 with vert2 if its wrong
        // so you can just check the inside indices and prob compare them somehow

        const vert0 = in_tri[inside_indices[0]];
        const vert1 = in_tri[inside_indices[1]];
        const vert2 = in_tri[outside_indices[0]];

        const tex0 = in_tex[inside_indices[0]];
        const tex1 = in_tex[inside_indices[1]];
        const tex2 = in_tex[outside_indices[0]];

        const t0 = getDistRatio(vert0, vert2, coord, plane_sign);
        const t1 = getDistRatio(vert1, vert2, coord, plane_sign);

        out_tris[0][0] = vert0;
        out_tris[0][1] = vert1;
        out_tris[0][2] = zm.lerp(vert0, vert2, t0);

        out_texs[0][0] = tex0;
        out_texs[0][1] = tex1;
        out_texs[0][2] = zm.lerp(tex0, tex2, t0);

        //

        out_tris[1][0] = vert1;
        out_tris[1][1] = out_tris[0][2];
        out_tris[1][2] = zm.lerp(vert1, vert2, t1);

        out_texs[1][0] = tex1;
        out_texs[1][1] = out_texs[0][2];
        out_texs[1][2] = zm.lerp(tex1, tex2, t1);

        if (std.math.sign(getTriangleNormal(out_tris[0])[2]) != std.math.sign(getTriangleNormal(in_tri)[2])) {
            out_tris[0] = getTriangleFlipped(out_tris[0]);
            out_texs[0] = getTriangleFlipped(out_texs[0]);
        }

        if (std.math.sign(getTriangleNormal(out_tris[1])[2]) != std.math.sign(getTriangleNormal(in_tri)[2])) {
            out_tris[1] = getTriangleFlipped(out_tris[1]);
            out_texs[1] = getTriangleFlipped(out_texs[1]);
        }

        return 2;
    }

    return 0;
}

//

pub fn drawLine(comptime config: root.utils.Config, buf: *Buffer(config), value: anytype, x0: i32, y0: i32, x1: i32, y1: i32) void {
    if (@abs(x1 - x0) > @abs(y1 - y0)) {
        if (x1 > x0) {
            drawLineH(config, buf, value, x0, y0, x1, y1);
        } else {
            drawLineH(config, buf, value, x1, y1, x0, y0);
        }
    } else {
        if (y1 > y0) {
            drawLineV(config, buf, value, x0, y0, x1, y1);
        } else {
            drawLineV(config, buf, value, x1, y1, x0, y0);
        }
    }
}
fn drawLineH(comptime config: root.utils.Config, buf: *Buffer(config), value: anytype, x0: i32, y0: i32, x1: i32, y1: i32) void {
    const dx = x1 - x0;
    var dy = y1 - y0;

    var dir: i32 = 1;

    if (dy < 0) {
        dir = -1;
        dy = -dy;
    }

    var p = 2 * dy - dx;
    var y = y0;

    for (0..@intCast(@abs(dx) + 1)) |x| {
        const final_x = x0 + @as(i32, @intCast(x));

        if (final_x > 0 and final_x < buf.width and y > 0 and y < buf.height)
            buf.setPos(@intCast(final_x), @intCast(y), value);

        if (p >= 0) {
            y += dir;
            p += 2 * (dy - dx);
        } else {
            p += 2 * dy;
        }
    }
}

fn drawLineV(comptime config: root.utils.Config, buf: *Buffer(config), value: anytype, x0: i32, y0: i32, x1: i32, y1: i32) void {
    const dy = y1 - y0;
    var dx = x1 - x0;

    var dir: i32 = 1;

    if (dx < 0) {
        dir = -1;
        dx = -dx;
    }

    var p = 2 * dx - dy;
    var x = x0;

    for (0..@intCast(@abs(dy) + 1)) |y| {
        const final_y = y0 + @as(i32, @intCast(y));

        if (x > 0 and x < buf.width and final_y > 0 and final_y < buf.height)
            buf.setPos(@intCast(x), @intCast(final_y), value);

        if (p >= 0) {
            x += dir;
            p += 2 * (dx - dy);
        } else {
            p += 2 * dx;
        }
    }
}
