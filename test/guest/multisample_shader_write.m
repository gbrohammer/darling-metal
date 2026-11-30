// Copyright (C) 2026 Lubos Dolezel
// A multisample texture with ShaderRead|ShaderWrite|RenderTarget usage, as ANGLE makes for the color buffer of an
// antialiased WebGL context, is made (a storage image where the device can write multisample storage images,
// else without that usage), can be rendered to and resolved, and reads back the cleared color.
// Exits 77 when there is no Metal device.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdlib.h>

static int failures;
#define CHECK(c) do { if (!(c)) { printf("FAIL line %d: %s\n", __LINE__, #c); failures++; } } while (0)

int main(void) {
	@autoreleasepool {
		id<MTLDevice> device = MTLCreateSystemDefaultDevice();
		if (device == nil) {
			printf("SKIP no Metal device\n");
			return 77;
		}
		MTLTextureDescriptor* descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat: MTLPixelFormatRGBA8Unorm
		                                                                                      width: 300 height: 150 mipmapped: NO];
		descriptor.textureType = MTLTextureType2DMultisample;
		descriptor.sampleCount = 4;
		descriptor.storageMode = MTLStorageModePrivate;
		descriptor.usage = MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite | MTLTextureUsageRenderTarget;
		id<MTLTexture> multisample = [device newTextureWithDescriptor: descriptor];
		CHECK(multisample != nil);
		if (multisample == nil) {
			printf("FAIL multisample_shader_write\n");
			return 1;
		}
		CHECK(multisample.sampleCount == 4 && multisample.textureType == MTLTextureType2DMultisample);

		MTLTextureDescriptor* resolveDescriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat: MTLPixelFormatRGBA8Unorm
		                                                                                             width: 300 height: 150 mipmapped: NO];
		resolveDescriptor.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
		resolveDescriptor.storageMode = MTLStorageModeShared;
		id<MTLTexture> resolved = [device newTextureWithDescriptor: resolveDescriptor];

		MTLRenderPassDescriptor* pass = [MTLRenderPassDescriptor renderPassDescriptor];
		pass.colorAttachments[0].texture = multisample;
		pass.colorAttachments[0].resolveTexture = resolved;
		pass.colorAttachments[0].loadAction = MTLLoadActionClear;
		pass.colorAttachments[0].storeAction = MTLStoreActionMultisampleResolve;
		pass.colorAttachments[0].clearColor = MTLClearColorMake(0.2, 0.4, 0.6, 1.0);
		id<MTLCommandQueue> queue = [device newCommandQueue];
		id<MTLCommandBuffer> commands = [queue commandBuffer];
		id<MTLRenderCommandEncoder> render = [commands renderCommandEncoderWithDescriptor: pass];
		[render endEncoding];
		[commands commit];
		[commands waitUntilCompleted];
		CHECK(commands.status == MTLCommandBufferStatusCompleted);

		uint8_t pixel[4];
		[resolved getBytes: pixel bytesPerRow: 4 * 300 fromRegion: MTLRegionMake2D(150, 75, 1, 1) mipmapLevel: 0];
		CHECK(abs(pixel[0] - 51) <= 1 && abs(pixel[1] - 102) <= 1 && abs(pixel[2] - 153) <= 1 && pixel[3] == 255);
	}
	printf(failures ? "FAIL multisample_shader_write\n" : "PASS multisample_shader_write\n");
	// Flushed now: a process that resolved a multisample texture crashes at exit (known issue, also without
	// ShaderWrite; see notes), and the result must not be lost with the buffered output.
	fflush(stdout);
	return failures ? 1 : 0;
}
