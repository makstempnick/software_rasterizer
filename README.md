# software_rasterizer
It's a 3D renderer that works entirely on the CPU!

# How to use it?
Run:  
`zig fetch --save git+https://github.com/makstempnick/software_rasterizer` 

Then in `build.zig` you do:  
```zig
const dep = b.dependency("software_rasterizer", .{ .optimize = .fast });
tests.root_module.addImport("renderer", dep.module("root"));
```

And once you `@import("renderer")` you can use it! You can find more on that in the `/examples`. You can run an example by doing:  
`zig build run -Dexample=example_name`  

and now you can enjoy rendering a teapot in 10fps XD unless I optimize it and that's surely down the roadmap!
