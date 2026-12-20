//! Renderer data.
//! You're free to modify this to render different stuff!

const root = @import("root.zig");

const std = root.std;
const zm = root.zm;
const utils = root.utils;

const Vec = zm.Vec;
const Mat = zm.Mat;

const CullMode = root.CullMode;

const Buffer = utils.Buffer;
const Sampler = root.Sampler;

const ColorBuf = Buffer(.{ .value_type = u8, .chunk_size = 4 });

const Self = @This();

/// Surface the Renderer will display to.
surface: ?*ColorBuf,

/// Used for storing depth data.
depth_buf: ?*Buffer(.{ .value_type = f32 }),

/// Model-View-Projection matrix.
mvp: Mat,

/// Model vertices.
vertices: []const Vec,

/// Model indices.
/// Each continuous 3 of these form a triangle.
/// Length must be a multiple of 3.
indices: []const usize,

/// Model texture coordinates.
/// These are used when mapping the texture.
/// Length must be same as `vertices` length.
tex_coords: []const Vec,

/// Texture to be mapped on the model.
texture: ?*const ColorBuf,

/// Used when sampling from the texture.
sampler: ?Sampler,

/// Which triangles to cull.
cull_mode: CullMode,

/// The maximum amount of threads that will be used when rendering.
thread_count: usize,

pub const default = Self{
    .surface = null,
    .depth_buf = null,
    .mvp = zm.identity(),
    .vertices = &.{},
    .indices = &.{},
    .tex_coords = &.{},
    .texture = null,
    .sampler = null,
    .cull_mode = .None,
    .thread_count = root.getOptimalThreadCount(),
};
