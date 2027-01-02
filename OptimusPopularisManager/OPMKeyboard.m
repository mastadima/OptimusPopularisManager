//
//  OPMKeyboard.m
//  OptimusPopularisManager
//
//  Created by Khaos Tian on 2/4/14.
//  Copyright (c) 2014 Oltica. All rights reserved.
//

#import "OPMKeyboard.h"
#import "OPMKeyboardView.h"
#import "OPMKeyButton.h"
#import "OPMDeviceManager.h"

@interface OPMKeyboard (){
    NSMutableDictionary     *_keyDictionary;
    NSMutableDictionary     *_defaultImages;
    
    OPMKeyboardView         *_keyboardView;
}

@end

@implementation OPMKeyboard

+ (BOOL)isAvailable
{
    return [OPMDeviceManager isAvailable];
}

- (OPMKeyboard *)initWithType:(NSString *)type
{
    if (self = [super init]) {
        _keyDictionary = [[NSMutableDictionary alloc]init];
        _defaultImages = [[NSMutableDictionary alloc]init];
        _keyDictionary = [NSMutableDictionary dictionaryWithContentsOfFile:[[NSBundle mainBundle]pathForResource:type ofType:@"plist"]];
        for (int i = 78; i>0; i--) {
            NSString *key = [NSString stringWithFormat:@"%i",i];
            NSMutableDictionary *obj = [[_keyDictionary objectForKey:@"screenSizes"]objectForKey:key];
            NSInteger keyIndex = i;
            NSInteger dataSize = 16384;
            if ([obj objectForKey:@"dataSize"]) {
                dataSize = [[obj objectForKey:@"dataSize"]integerValue];
            }
            OPMKeyButton *button = [[OPMKeyButton alloc]initWithButtonIndex:keyIndex size:NSSizeFromString([obj objectForKey:@"screenSize"]) dataSize:dataSize];
            [button setText:[[[_keyDictionary objectForKey:@"defaultLayout"] objectForKey:key] objectForKey:@"keyName"]];
            [_defaultImages setObject:[button currentImage] forKey:key];
            [obj setObject:button forKey:@"button"];
        }
        _keyboardView = [[OPMKeyboardView alloc]initWithKeyboard:self Dictionary:_keyDictionary];
    }
    return self;
}

- (OPMKeyboardView *)keyboardView
{
    return _keyboardView;
}

- (void)updateButton:(NSString *)index withImage:(NSImage *)image
{
    if ([[_keyDictionary objectForKey:@"screenSizes"] objectForKey:index]) {
        OPMKeyButton *button = [[[_keyDictionary objectForKey:@"screenSizes"] objectForKey:index]objectForKey:@"button"];
        [button setImage:image];
    }
}

- (void)updateButtonLocally:(NSString *)index withImage:(NSImage *)image
{
    if ([[_keyDictionary objectForKey:@"screenSizes"] objectForKey:index]) {
        OPMKeyButton *button = [[[_keyDictionary objectForKey:@"screenSizes"] objectForKey:index]objectForKey:@"button"];
        [button setImageLocally:image];
    }
}

- (NSUInteger)loadDeviceImagesFromStorage
{
    NSURL *deviceURL = [OPMDeviceManager deviceDirectoryURL];
    if (!deviceURL) {
        [OPMDeviceManager appendDiagnosticEvent:@"device image read skipped"
                                        details:@{@"reason": @"VOPTIMUS not mounted"}];
        return 0;
    }

    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSUInteger loadedCount = 0;
    NSUInteger failedCount = 0;
    for (NSInteger keyIndex = 1; keyIndex <= 78; keyIndex++) {
        NSString *key = [NSString stringWithFormat:@"%ld", (long)keyIndex];
        NSString *relativePath = [NSString stringWithFormat:@"dynamic/%03ld.sys", (long)keyIndex];
        NSURL *fileURL = [[deviceURL URLByAppendingPathComponent:@"dynamic" isDirectory:YES]
                          URLByAppendingPathComponent:[NSString stringWithFormat:@"%03ld.sys", (long)keyIndex]];
        if (![fileManager fileExistsAtPath:fileURL.path]) {
            continue;
        }

        NSError *readError = nil;
        NSData *data = [OPMDeviceManager readDataAtRelativePath:relativePath error:&readError];
        if (!data) {
            failedCount++;
            continue;
        }

        NSDictionary *keyInfo = [[_keyDictionary objectForKey:@"screenSizes"] objectForKey:key];
        OPMKeyButton *button = keyInfo[@"button"];
        NSError *imageError = nil;
        NSImage *image = [button imageFromDeviceData:data error:&imageError];
        if (!image) {
            failedCount++;
            [OPMDeviceManager appendDiagnosticEvent:@"device image decode failed"
                                            details:@{@"key": @(keyIndex),
                                                      @"bytes": @(data.length),
                                                      @"error": imageError.localizedDescription ?: @"unknown error"}];
            continue;
        }
        [button setImageLocally:image];
        loadedCount++;
    }

    [_keyboardView refreshImages];
    [OPMDeviceManager appendDiagnosticEvent:@"device images loaded"
                                    details:@{@"loaded": @(loadedCount), @"failed": @(failedCount)}];
    return loadedCount;
}

- (void)resetButtonImages
{
    [_defaultImages enumerateKeysAndObjectsUsingBlock:^(NSString *index, NSImage *image, BOOL *stop) {
        OPMKeyButton *button = [[[_keyDictionary objectForKey:@"screenSizes"] objectForKey:index] objectForKey:@"button"];
        [button setImageLocally:image];
    }];
}

@end
