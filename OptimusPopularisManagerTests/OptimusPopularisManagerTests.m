//
//  OptimusPopularisManagerTests.m
//  OptimusPopularisManagerTests
//
//  Created by Khaos Tian on 2/4/14.
//  Copyright (c) 2014 Oltica. All rights reserved.
//

#import <XCTest/XCTest.h>
#import "../OptimusPopularisManager/OPMKeyButton.h"
#import "../OptimusPopularisManager/OPMDeviceManager.h"
#import "../OptimusPopularisManager/OPMProfileStore.h"
#import "../OptimusPopularisManager/OPMMediaImporter.h"
#import <string.h>

@interface OptimusPopularisManagerTests : XCTestCase

@end

@implementation OptimusPopularisManagerTests

- (void)setUp
{
    [super setUp];
    // Put setup code here. This method is called before the invocation of each test method in the class.
}

- (void)tearDown
{
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

- (NSString *)uniqueProfileIdentifier
{
    return [NSString stringWithFormat:@"org.oltica.tests.%@", [[[NSUUID UUID] UUIDString] lowercaseString]];
}

- (void)removeTestProfile:(NSString *)bundleIdentifier
{
    NSURL *applicationSupportURL = [[NSFileManager defaultManager] URLForDirectory:NSApplicationSupportDirectory
                                                                           inDomain:NSUserDomainMask
                                                                  appropriateForURL:nil
                                                                             create:NO
                                                                              error:nil];
    NSURL *profileURL = [[applicationSupportURL URLByAppendingPathComponent:@"OptimusPopularisManager" isDirectory:YES]
                         URLByAppendingPathComponent:@"Profiles" isDirectory:YES];
    profileURL = [profileURL URLByAppendingPathComponent:bundleIdentifier isDirectory:YES];
    [[NSFileManager defaultManager] removeItemAtURL:profileURL error:nil];
}

- (void)testMacroAcceptsExactly32Steps
{
    NSString *bundleIdentifier = [self uniqueProfileIdentifier];
    NSMutableArray<NSString *> *steps = [NSMutableArray array];
    for (NSUInteger index = 0; index < 32; index++) {
        [steps addObject:[NSString stringWithFormat:@"KEY:%lu", (unsigned long)index]];
    }

    NSError *error = nil;
    BOOL saved = [[OPMProfileStore sharedStore] saveMacroSteps:steps
                                                        forKey:1
                                              bundleIdentifier:bundleIdentifier
                                                         error:&error];

    XCTAssertTrue(saved, @"%@", error);
    XCTAssertEqual([[OPMProfileStore sharedStore] macroStepsForKey:1 bundleIdentifier:bundleIdentifier error:&error].count, 32u);
    XCTAssertNil(error);
    [self removeTestProfile:bundleIdentifier];
}

- (void)testMacroRejectsMoreThan32Steps
{
    NSString *bundleIdentifier = [self uniqueProfileIdentifier];
    NSMutableArray<NSString *> *steps = [NSMutableArray array];
    for (NSUInteger index = 0; index < 33; index++) {
        [steps addObject:[NSString stringWithFormat:@"KEY:%lu", (unsigned long)index]];
    }

    NSError *error = nil;
    BOOL saved = [[OPMProfileStore sharedStore] saveMacroSteps:steps
                                                        forKey:1
                                              bundleIdentifier:bundleIdentifier
                                                         error:&error];

    XCTAssertFalse(saved);
    XCTAssertNotNil(error);
    [self removeTestProfile:bundleIdentifier];
}

- (void)testMediaImporterRejectsRemoteURLs
{
    NSError *error = nil;
    NSImage *image = [OPMMediaImporter imageForMediaAtURL:[NSURL URLWithString:@"https://example.com/image.png"]
                                                    error:&error];

    XCTAssertNil(image);
    XCTAssertNotNil(error);
}

- (void)testDeviceImageDataUsesTightlyPackedRGBPixels
{
    OPMKeyButton *key = [[OPMKeyButton alloc] initWithButtonIndex:1
                                                             size:NSMakeSize(104, 72)
                                                         dataSize:22528];
    NSImage *image = [[NSImage alloc] initWithSize:NSMakeSize(104, 72)];
    [image lockFocus];
    [[NSColor redColor] setFill];
    NSRectFill(NSMakeRect(0, 0, 104, 72));
    [image unlockFocus];

    NSError *error = nil;
    NSData *data = [key deviceDataForImage:image error:&error];

    XCTAssertNotNil(data, @"%@", error);
    if (!data) {
        return;
    }
    XCTAssertEqual(data.length, 22464u);
    const uint8_t *bytes = data.bytes;
    XCTAssertGreaterThan(bytes[0], 200);
    XCTAssertLessThan(bytes[1], 10);
    XCTAssertLessThan(bytes[2], 10);
}

- (void)testDeviceImageDataPreservesImageOrientation
{
    const uint8_t pixels[] = {
        255, 0, 0, 255, 0, 0, 0, 255,
        0, 0, 255, 255, 255, 255, 255, 255
    };
    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                     pixelsWide:2
                                                                     pixelsHigh:2
                                                                  bitsPerSample:8
                                                                samplesPerPixel:4
                                                                       hasAlpha:YES
                                                                       isPlanar:NO
                                                                 colorSpaceName:NSDeviceRGBColorSpace
                                                                    bytesPerRow:8
                                                                   bitsPerPixel:32];
    memcpy(bitmap.bitmapData, pixels, sizeof(pixels));
    NSImage *image = [[NSImage alloc] initWithSize:NSMakeSize(2, 2)];
    [image addRepresentation:bitmap];
    OPMKeyButton *key = [[OPMKeyButton alloc] initWithButtonIndex:1
                                                             size:NSMakeSize(2, 2)
                                                         dataSize:16];

    NSError *error = nil;
    NSData *data = [key deviceDataForImage:image error:&error];

    XCTAssertNotNil(data, @"%@", error);
    if (!data) {
        return;
    }
    const uint8_t expected[] = {
        255, 0, 0, 0, 255, 0,
        0, 0, 255, 255, 255, 255
    };
    XCTAssertEqual(data.length, sizeof(expected));
    XCTAssertEqual(memcmp(data.bytes, expected, sizeof(expected)), 0);
}

- (void)testDeviceImageCanBeRestoredFromPackedRGBData
{
    OPMKeyButton *key = [[OPMKeyButton alloc] initWithButtonIndex:1
                                                             size:NSMakeSize(2, 2)
                                                         dataSize:16];
    const uint8_t pixels[] = {
        255, 0, 0, 255, 0, 0,
        255, 0, 0, 255, 0, 0
    };

    NSError *error = nil;
    NSImage *image = [key imageFromDeviceData:[NSData dataWithBytes:pixels length:sizeof(pixels)] error:&error];

    XCTAssertNotNil(image, @"%@", error);
    if (!image) {
        return;
    }
    XCTAssertEqualWithAccuracy(image.size.width, 2.0, 0.0);
    XCTAssertEqualWithAccuracy(image.size.height, 2.0, 0.0);
    NSBitmapImageRep *bitmap = (NSBitmapImageRep *)image.representations.firstObject;
    XCTAssertNotNil(bitmap);
    if (!bitmap) {
        return;
    }
    XCTAssertEqual(bitmap.samplesPerPixel, 3);
    XCTAssertEqual(bitmap.bitmapData[0], 255);
    XCTAssertEqual(bitmap.bitmapData[1], 0);
    XCTAssertEqual(bitmap.bitmapData[2], 0);
}

- (void)testDeviceImageRejectsShortPackedRGBData
{
    OPMKeyButton *key = [[OPMKeyButton alloc] initWithButtonIndex:1
                                                             size:NSMakeSize(2, 2)
                                                         dataSize:16];

    NSError *error = nil;
    NSImage *image = [key imageFromDeviceData:[NSData dataWithLength:11] error:&error];

    XCTAssertNil(image);
    XCTAssertNotNil(error);
}

- (void)testDeviceImageDataRejectsBufferSmallerThanPixels
{
    OPMKeyButton *key = [[OPMKeyButton alloc] initWithButtonIndex:1
                                                             size:NSMakeSize(2, 2)
                                                         dataSize:11];
    NSImage *image = [[NSImage alloc] initWithSize:NSMakeSize(2, 2)];

    NSError *error = nil;
    NSData *data = [key deviceDataForImage:image error:&error];

    XCTAssertNil(data);
    XCTAssertNotNil(error);
}

- (void)testDiagnosticLogStoresDeviceWriteFailureDetails
{
    NSString *marker = [[NSUUID UUID] UUIDString];
    [OPMDeviceManager appendDiagnosticEvent:@"test write failure"
                                    details:@{@"path": @"dynamic/014.sys",
                                              @"marker": marker,
                                              @"error": @"volume is out of space"}];
    NSString *log = [[NSString alloc] initWithData:[OPMDeviceManager diagnosticLogData]
                                          encoding:NSUTF8StringEncoding];

    XCTAssertTrue([log containsString:marker]);
    XCTAssertTrue([log containsString:@"dynamic/014.sys"]);
    XCTAssertTrue([log containsString:@"volume is out of space"]);
}

@end
