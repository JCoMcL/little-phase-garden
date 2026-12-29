#+build wasm32
package main

import "base:runtime"

// Odin's wasm allocator grows memory without telling emscripten, which breaks both.
// So on the web everything has to be allocated with emscripten's malloc.
// This means any proc "c" callback needs `context = web_context()`, not runtime.default_context().

foreign import libc "env.o"
@(default_calling_convention="c")
foreign libc {
	aligned_alloc :: proc(alignment, size:uint) -> rawptr ---
	@(link_name="free")
	c_free :: proc(ptr:rawptr) ---
}

web_context :: proc "contextless" () -> runtime.Context {
	out := runtime.default_context()
	out.allocator = {web_allocator_proc, nil}
	// keep Odin's own temp arena, since temp guards only work on that one
	runtime.global_default_temp_allocator_data.arena.backing_allocator = out.allocator
	return out
}

web_allocator_proc :: proc(data:rawptr, mode:runtime.Allocator_Mode, size, alignment:int, old:rawptr, old_size:int, loc := #caller_location) -> ([]u8, runtime.Allocator_Error) {
	switch mode {
		case .Alloc, .Alloc_Non_Zeroed, .Resize, .Resize_Non_Zeroed:
			if size == 0 {
				if mode == .Resize || mode == .Resize_Non_Zeroed do c_free(old)
				return nil, nil
			}
			align := max(alignment, 16)
			ptr := ([^]u8)(aligned_alloc(uint(align), uint(runtime.align_forward_int(size, align))))
			if ptr == nil do return nil, .Out_Of_Memory

			kept := 0
			if (mode == .Resize || mode == .Resize_Non_Zeroed) && old != nil {
				kept = min(size, old_size)
				runtime.mem_copy_non_overlapping(ptr, old, kept)
				c_free(old)
			}
			if mode == .Alloc || mode == .Resize do runtime.mem_zero(ptr[kept:], size - kept)
			return ptr[:size], nil
		case .Free:
			c_free(old)
			return nil, nil
		case .Free_All, .Query_Features, .Query_Info:
	}
	return nil, .Mode_Not_Implemented
}
