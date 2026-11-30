// SPDX-FileCopyrightText: 2026 Darling Developers
// SPDX-License-Identifier: MPL-2.0

// Debug groups and signposts: names that Metal's tools (the frame capture, Instruments) show around the commands
// of a command buffer or an encoder. They change nothing about the work, and nothing here records them; with
// DARLING_METAL_DEBUG set they are logged. Dawn (Chromium's WebGPU, Skia Graphite) brackets its passes with them.

#import <Metal/MTLBlitCommandEncoderInternal.h>
#import <Metal/MTLCommandBufferInternal.h>
#import <Metal/MTLComputeCommandEncoderInternal.h>
#import <Metal/MTLParallelRenderCommandEncoderInternal.h>
#import <Metal/MTLRenderCommandEncoderInternal.h>
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include <stdio.h>
#include <objc/runtime.h>

static void logDebugMarker(id object, const char *what, NSString *name) {
	static int enabled = -1;
	if (enabled < 0)
		enabled = getenv("DARLING_METAL_DEBUG") != NULL;
	if (enabled)
		fprintf(stderr, "Metal: %s %s %s\n", object_getClassName(object), what, name ? [name UTF8String] : "");
}

#define MTL_DEBUG_GROUPS(cls)                                                     \
	@implementation cls (DebugGroups)                                             \
	- (void)pushDebugGroup: (NSString*)string { logDebugMarker(self, "push", string); } \
	- (void)popDebugGroup { logDebugMarker(self, "pop", nil); }                  \
	@end

#define MTL_DEBUG_SIGNPOSTS(cls)                                                  \
	@implementation cls (DebugSignposts)                                          \
	- (void)insertDebugSignpost: (NSString*)string { logDebugMarker(self, "signpost", string); } \
	@end

MTL_DEBUG_GROUPS(MTLCommandBufferInternal)
MTL_DEBUG_GROUPS(MTLBlitCommandEncoderInternal)
MTL_DEBUG_GROUPS(MTLComputeCommandEncoderInternal)
MTL_DEBUG_GROUPS(MTLRenderCommandEncoderInternal)
MTL_DEBUG_GROUPS(MTLParallelRenderCommandEncoderInternal)
MTL_DEBUG_SIGNPOSTS(MTLBlitCommandEncoderInternal)
MTL_DEBUG_SIGNPOSTS(MTLComputeCommandEncoderInternal)
MTL_DEBUG_SIGNPOSTS(MTLRenderCommandEncoderInternal)
MTL_DEBUG_SIGNPOSTS(MTLParallelRenderCommandEncoderInternal)
