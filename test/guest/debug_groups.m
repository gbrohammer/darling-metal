// Copyright (C) 2026 Lubos Dolezel
// Debug groups and signposts on a command buffer and on every kind of encoder: they are answered (Dawn calls them
// around its passes) and change nothing about the work.
// Exits 77 when there is no Metal device.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

static int failures;
#define CHECK(c) do { if (!(c)) { printf("FAIL line %d: %s\n", __LINE__, #c); failures++; } } while (0)

int main(void) {
	@autoreleasepool {
		id<MTLDevice> device = MTLCreateSystemDefaultDevice();
		if (device == nil) {
			printf("SKIP no Metal device\n");
			return 77;
		}
		id<MTLCommandQueue> queue = [device newCommandQueue];
		id<MTLBuffer> buffer = [device newBufferWithLength: 16 options: MTLResourceStorageModeShared];
		memset(buffer.contents, 0, 16);

		id<MTLCommandBuffer> commands = [queue commandBuffer];
		[commands pushDebugGroup: @"outer"];
		id<MTLBlitCommandEncoder> blit = [commands blitCommandEncoder];
		[blit pushDebugGroup: @"fill"];
		[blit insertDebugSignpost: @"here"];
		[blit fillBuffer: buffer range: NSMakeRange(0, 16) value: 0x5a];
		[blit popDebugGroup];
		[blit endEncoding];
		id<MTLComputeCommandEncoder> compute = [commands computeCommandEncoder];
		[compute pushDebugGroup: @"compute"];
		[compute insertDebugSignpost: @"nothing"];
		[compute popDebugGroup];
		[compute endEncoding];
		[commands popDebugGroup];
		[commands commit];
		[commands waitUntilCompleted];
		CHECK(commands.status == MTLCommandBufferStatusCompleted);
		CHECK(((const uint8_t*) buffer.contents)[0] == 0x5a && ((const uint8_t*) buffer.contents)[15] == 0x5a);

		// the render encoders answer them too (no pass needed to ask)
		MTLRenderPassDescriptor* pass = [MTLRenderPassDescriptor renderPassDescriptor];
		MTLTextureDescriptor* descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat: MTLPixelFormatRGBA8Unorm width: 4 height: 4 mipmapped: NO];
		descriptor.usage = MTLTextureUsageRenderTarget;
		pass.colorAttachments[0].texture = [device newTextureWithDescriptor: descriptor];
		pass.colorAttachments[0].loadAction = MTLLoadActionClear;
		commands = [queue commandBuffer];
		id<MTLRenderCommandEncoder> render = [commands renderCommandEncoderWithDescriptor: pass];
		[render pushDebugGroup: @"render"];
		[render insertDebugSignpost: @"draw"];
		[render popDebugGroup];
		[render endEncoding];
		id<MTLParallelRenderCommandEncoder> parallel = [commands parallelRenderCommandEncoderWithDescriptor: pass];
		CHECK([parallel respondsToSelector: @selector(pushDebugGroup:)] && [parallel respondsToSelector: @selector(insertDebugSignpost:)]);
		[parallel pushDebugGroup: @"parallel"];
		[parallel popDebugGroup];
		[parallel endEncoding];
		[commands commit];
		[commands waitUntilCompleted];
		CHECK(commands.status == MTLCommandBufferStatusCompleted);
	}
	printf(failures ? "FAIL debug_groups\n" : "PASS debug_groups\n");
	return failures ? 1 : 0;
}
