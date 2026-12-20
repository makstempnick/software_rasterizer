pub const std = @import("std");
pub const utils = @import("utils");
pub const zm = @import("zm");
pub const math = @import("math.zig");

pub const Renderer = @import("Renderer.zig");
pub const RendererData = @import("RendererData.zig");
pub const RendererInternal = @import("RendererInternal.zig");
pub const Sampler = @import("Sampler.zig");

//

const Allocator = std.mem.Allocator;

const Vec = zm.Vec;
const Mat = zm.Mat;
const Quat = zm.Quat;

const Line = math.Line;
const Plane = math.Plane;
const WorldTriangle = math.WorldTriangle;

const Buffer = utils.Buffer;

/// Errors the Renderer can return.
pub const RenderError = error{
    /// Renderer is not initialized.
    /// Remember to `.init()` it before attempting to `.draw()`!!
    NotInit,

    /// Renderer has no output.
    /// Remember to set a `surface` or `depth_buf` for it!!!!
    NoOutput,

    /// Renderer has no vertices to render.
    /// Set them by accessing the Renderer's `config.vertices`.
    NoVertices,

    /// Renderer has no indices to form triangles.
    /// Set them by accessing the Renderer's `config.indices`.
    NoIndices,

    /// Renderer has no Sampler to use for texture sampling.
    /// Set it by accessing the Renderer's `config.sampler`.
    NoSampler,

    /// Renderer's `depth_buf` size is different from `surface` size.
    IncorrectDepthBufSize,

    /// Renderer's `indices` length is not a multiple of 3.
    IncorrectIndicesCount,

    /// Renderer's `tex_coords` length is different from `vertices` length.
    IncorrectTexCoordsCount,

    /// Multithreading failed.
    /// idk why
    ThreadFail,

    /// Renderer couldn't not allocate new memory.
    MemoryError,
};

/// Which triangles to discard during rendering.
pub const CullMode = enum {
    /// Discard triangles facing away from the player.
    Back,

    /// Discard triangles facing toward the player.
    Front,

    /// Don't discard any triangles.
    None,
};

/// How out-of-bounds texture coordinates will be handled.
pub const WrapMode = enum {
    /// The coordinates will be clamped to nearest in-bounds coordinates
    Clamp,

    /// The coordinates will "wrap", causing the texture to repeat itself.
    Repeat,
};

/// How to sample colors from texture.
pub const FilterMode = enum {
    /// Samples from position closest to given sample position.
    Nearest,

    /// Linearly interpolates between sampled colors.
    Linear,
};
pub fn getOptimalThreadCount() usize {
    if (@inComptime())
        return 1
    else
        return std.Thread.getCpuCount() catch 1;
}
