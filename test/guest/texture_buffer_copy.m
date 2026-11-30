// Copyright (C) 2026 Lubos Dolezel
// Texture to buffer copies through both selectors MTLBlitCommandEncoder.h declares,
// copyFromTexture:...destinationBytesPerImage: and the same with options:, and the copy back. The header's
// documentation comment names the second with a "sourceOptions:" part that the declaration does not have;
// an encoder answers the declared selector only (as on macOS 27.2). Dawn (Chromium's WebGPU, Skia Graphite)
// reads textures back with the options: form.
// Exits 77 when there is no Metal device.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <string.h>

static int failures;
#define CHECK(c) do { if (!(c)) { printf("FAIL line %d: %s\n", __LINE__, #c); failures++; } } while (0)

enum { kWidth = 4, kHeight = 2, kRow = kWidth * 4, kRowPitch = 256 };

int main(void) {
	@autoreleasepool {
		id<MTLDevice> device = MTLCreateSystemDefaultDevice();
		if (device == nil) {
			printf("SKIP no Metal device\n");
			return 77;
		}
		id<MTLCommandQueue> queue = [device newCommandQueue];

		MTLTextureDescriptor* descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat: MTLPixelFormatRGBA8Unorm
		                                                                                      width: kWidth height: kHeight mipmapped: NO];
		descriptor.storageMode = MTLStorageModeShared;
		id<MTLTexture> texture = [device newTextureWithDescriptor: descriptor];
		uint8_t texels[kHeight * kRow];
		for (int i = 0; i < (int) sizeof texels; i++)
			texels[i] = (uint8_t) (i * 7 + 3);
		[texture replaceRegion: MTLRegionMake2D(0, 0, kWidth, kHeight) mipmapLevel: 0 withBytes: texels bytesPerRow: kRow];

		// two buffers with rows kRowPitch apart, one per selector
		id<MTLBuffer> plain = [device newBufferWithLength: kRowPitch * kHeight options: MTLResourceStorageModeShared];
		id<MTLBuffer> withOptions = [device newBufferWithLength: kRowPitch * kHeight options: MTLResourceStorageModeShared];
		memset(plain.contents, 0xee, plain.length);
		memset(withOptions.contents, 0xee, withOptions.length);

		id<MTLCommandBuffer> commands = [queue commandBuffer];
		id<MTLBlitCommandEncoder> blit = [commands blitCommandEncoder];
		CHECK([blit respondsToSelector: @selector(copyFromTexture:sourceSlice:sourceLevel:sourceOrigin:sourceSize:toBuffer:destinationOffset:destinationBytesPerRow:destinationBytesPerImage:options:)]);
		CHECK(![blit respondsToSelector: NSSelectorFromString(@"copyFromTexture:sourceSlice:sourceLevel:sourceOrigin:sourceSize:sourceOptions:toBuffer:destinationOffset:destinationBytesPerRow:destinationBytesPerImage:options:")]);
		[blit copyFromTexture: texture sourceSlice: 0 sourceLevel: 0 sourceOrigin: MTLOriginMake(0, 0, 0)
		           sourceSize: MTLSizeMake(kWidth, kHeight, 1) toBuffer: plain destinationOffset: 0
		destinationBytesPerRow: kRowPitch destinationBytesPerImage: kRowPitch * kHeight];
		[blit copyFromTexture: texture sourceSlice: 0 sourceLevel: 0 sourceOrigin: MTLOriginMake(0, 0, 0)
		           sourceSize: MTLSizeMake(kWidth, kHeight, 1) toBuffer: withOptions destinationOffset: 0
		destinationBytesPerRow: kRowPitch destinationBytesPerImage: kRowPitch * kHeight options: MTLBlitOptionNone];
		[blit endEncoding];
		[commands commit];
		[commands waitUntilCompleted];
		CHECK(commands.status == MTLCommandBufferStatusCompleted);

		for (int y = 0; y < kHeight; y++) {
			const uint8_t* a = (const uint8_t*) plain.contents + y * kRowPitch;
			const uint8_t* b = (const uint8_t*) withOptions.contents + y * kRowPitch;
			CHECK(memcmp(a, texels + y * kRow, kRow) == 0);
			CHECK(memcmp(b, texels + y * kRow, kRow) == 0);
			// the copy writes the rows only, not the padding between them
			CHECK(a[kRow] == 0xee && b[kRow] == 0xee);
		}

		// and back: the buffer's rows into a second texture with copyFromBuffer:...options:
		id<MTLTexture> back = [device newTextureWithDescriptor: descriptor];
		commands = [queue commandBuffer];
		blit = [commands blitCommandEncoder];
		[blit copyFromBuffer: withOptions sourceOffset: 0 sourceBytesPerRow: kRowPitch sourceBytesPerImage: kRowPitch * kHeight
		          sourceSize: MTLSizeMake(kWidth, kHeight, 1) toTexture: back destinationSlice: 0 destinationLevel: 0
		   destinationOrigin: MTLOriginMake(0, 0, 0) options: MTLBlitOptionNone];
		[blit endEncoding];
		[commands commit];
		[commands waitUntilCompleted];
		uint8_t readBack[kHeight * kRow];
		[back getBytes: readBack bytesPerRow: kRow fromRegion: MTLRegionMake2D(0, 0, kWidth, kHeight) mipmapLevel: 0];
		CHECK(memcmp(readBack, texels, sizeof texels) == 0);
	}
	printf(failures ? "FAIL texture_buffer_copy\n" : "PASS texture_buffer_copy\n");
	return failures ? 1 : 0;
}
