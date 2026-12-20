//! Internal data used by the Renderer.
//! You should not modify this yourself unless you know what you're doing.

const root = @import("root.zig");
const std = root.std;

const zm = root.zm;
const utils = root.utils;
const math = root.math;

const Allocator = std.mem.Allocator;

const Vec = zm.Vec;
const Mat = zm.Mat;
const Quat = zm.Quat;

const Self = @This();

is_init: bool,

vertex_buf: std.ArrayList(Vec),
tex_coord_buf: std.ArrayList(Vec),
index_buf: std.ArrayList(usize),

pub const default = Self{
    .is_init = false,

    .vertex_buf = .empty,
    .tex_coord_buf = .empty,
    .index_buf = .empty,
};
