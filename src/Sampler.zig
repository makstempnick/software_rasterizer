//! Used for sampling colors from textures.

const root = @import("root.zig");

const std = root.std;
const zm = root.zm;
const utils = root.utils;
const math = root.math;

const Buffer = utils.Buffer;

const Self = @This();

wrap_mode_u: root.WrapMode,
wrap_mode_v: root.WrapMode,
filter_mode: root.FilterMode,

pub fn sample(self: *const Self, buf: *const Buffer(.{ .value_type = u8, .chunk_size = 4 }), u: f32, v: f32, w: f32) math.RGBA {
    const sample_u = switch (self.wrap_mode_u) {
        .Clamp => std.math.clamp(u / w, 0, 1),
        .Repeat => @abs(u / w) - @floor(@abs(u / w)),
    };

    const sample_v = switch (self.wrap_mode_v) {
        .Clamp => std.math.clamp(v / w, 0, 1),
        .Repeat => @abs(v / w) - @floor(@abs(v / w)),
    };

    return switch (self.filter_mode) {
        .Nearest => buf.getPerc(sample_u, sample_v),
        .Linear => blk: {
            // the performance is really ass with this one ..,,.,.,.,.,.
            // prob should think about mipmaps

            const perc_x = sample_u * @as(f32, @floatFromInt(buf.width - 1));
            const perc_y = sample_v * @as(f32, @floatFromInt(buf.height - 1));

            const x0: usize = @trunc(perc_x);
            const y0: usize = @trunc(perc_y);

            var x1 = x0 + 1;
            var y1 = y0 + 1;

            x1 = std.math.clamp(x1, 0, buf.width - 1);
            y1 = std.math.clamp(y1, 0, buf.height - 1);

            const color_0 = buf.getPos(x0, y0);
            const color_1 = buf.getPos(x1, y0);
            const color_2 = buf.getPos(x0, y1);
            const color_3 = buf.getPos(x1, y1);

            const tx = zm.lerpInverseV(@as(f32, @floatFromInt(x0)), @as(f32, @floatFromInt(x1)), perc_x);
            const ty = zm.lerpInverseV(@as(f32, @floatFromInt(y0)), @as(f32, @floatFromInt(y1)), perc_y);

            const color_x0 = math.lerpColor(color_0, color_1, tx);
            const color_x1 = math.lerpColor(color_2, color_3, tx);

            break :blk math.lerpColor(color_x0, color_x1, ty);
        },
    };
}
