//
//  OPMKeyButton.m
//  OptimusPopularisManager
//
//  Created by Khaos Tian on 2/4/14.
//  Copyright (c) 2014 Oltica. All rights reserved.
//

#import "OPMKeyButton.h"
#import "OPMUpdateQueue.h"
#import "OPMDeviceManager.h"
#import <string.h>

@interface OPMKeyButton (){
    OPMPlugin    *_plugin;
    NSSize       _size;
    NSString     *_currentText;
    NSImage      *_currentImage;
    
    NSInteger    _dataSize;
    NSUInteger   _imageUpdateGeneration;
}

- (void)setImage:(NSImage *)newImage writeToDevice:(BOOL)writeToDevice;

@property (readwrite,nonatomic) NSInteger index;

@end

@implementation OPMKeyButton

-(OPMKeyButton *)initWithButtonIndex:(NSInteger)index size:(NSSize)size dataSize:(NSInteger)dataSize
{
    if (self = [super init]) {
        _index = index;
        _size = size;
        _dataSize = dataSize;
    }
    return self;
}

-(void)setDisplayPlugin:(OPMPlugin *)plugin
{
    if (_plugin) {
        [_plugin deactivate];
    }
    _plugin = plugin;
    [_plugin activate];
}

-(void)setText:(NSString *)text
{
    _currentText = text;
    NSImage *image = [[NSImage alloc]initWithSize:_size];
    [image lockFocus];
    //// Abstracted Attributes
    NSString* textContent = text;
    NSFont* font = [NSFont boldSystemFontOfSize: 20];
    
    //// Text Drawing
    NSRect textRect = NSMakeRect(0, 0, _size.width, _size.height);
    NSBezierPath* textPath = [NSBezierPath bezierPathWithRect: textRect];
    [[NSColor blackColor] setFill];
    [textPath fill];
    NSMutableParagraphStyle* textStyle = [[NSMutableParagraphStyle defaultParagraphStyle] mutableCopy];
    [textStyle setAlignment: NSTextAlignmentCenter];
    
    NSDictionary* textFontAttributes = [NSDictionary dictionaryWithObjectsAndKeys:
                                        font, NSFontAttributeName,
                                        [NSColor whiteColor], NSForegroundColorAttributeName,
                                        textStyle, NSParagraphStyleAttributeName, nil];
    CGFloat fontHeight = font.pointSize;
    CGFloat yOffset = (textRect.size.height - fontHeight) / 2.0;
    textRect = CGRectMake(0, yOffset, textRect.size.width, fontHeight+6.0);
    
    [textContent drawInRect: NSOffsetRect(textRect, 0, 1) withAttributes: textFontAttributes];
    [image unlockFocus];
    [self setImageLocally:image];
}

-(NSImage *)currentImage
{
    return _currentImage;
}

-(void)setImage:(NSImage *)newImage
{
    [self setImage:newImage writeToDevice:YES];
}

- (void)setImageLocally:(NSImage *)newImage
{
    [self setImage:newImage writeToDevice:NO];
}

- (void)setImage:(NSImage *)newImage writeToDevice:(BOOL)writeToDevice
{
    if (!newImage) {
        return;
    }
    NSUInteger generation;
    @synchronized (self) {
        _currentImage = newImage;
        generation = ++_imageUpdateGeneration;
    }
    if (!writeToDevice) {
        return;
    }

    [OPMDeviceManager appendDiagnosticEvent:@"key image update requested"
                                    details:@{@"key": @(_index), @"generation": @(generation)}];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSImage *image = [self prepareImageForDisplay:newImage size:self->_size];
        NSError *encodingError = nil;
        NSData *imageData = [self deviceDataForImage:image error:&encodingError];
        if (!imageData) {
            [OPMDeviceManager appendDiagnosticEvent:@"key image encoding failed"
                                            details:@{@"key": @(self->_index),
                                                      @"width": @(self->_size.width),
                                                      @"height": @(self->_size.height),
                                                      @"bufferBytes": @(self->_dataSize),
                                                      @"error": encodingError.localizedDescription ?: @"unknown error"}];
            NSLog(@"Could not encode key %ld image: %@", (long)self->_index, encodingError);
            return;
        }

        [OPMDeviceManager appendDiagnosticEvent:@"key image encoded"
                                        details:@{@"key": @(self->_index), @"bytes": @(imageData.length)}];
        [[OPMUpdateQueue sharedQueue]addOperationWithBlock:^{
            @synchronized (self) {
                if (generation != self->_imageUpdateGeneration) {
                    [OPMDeviceManager appendDiagnosticEvent:@"key image write superseded"
                                                    details:@{@"key": @(self->_index), @"generation": @(generation)}];
                    return;
                }
            }
            NSError *error = nil;
            NSString *relativePath = [NSString stringWithFormat:@"dynamic/%03ld.sys", (long)self->_index];
            if (![OPMDeviceManager writeData:imageData toRelativePath:relativePath error:&error] &&
                ![error.domain isEqualToString:OPMDeviceManagerErrorDomain]) {
                NSLog(@"Could not update key %ld: %@", (long)self->_index, error);
            }
        }];
    });
}

- (NSImage*)prepareImageForDisplay:(NSImage *)sourceImage size:(NSSize)size
{
    NSRect targetFrame = NSMakeRect(0, 0, size.width, size.height);
    NSImage* targetImage = nil;
    
    NSImageRep *sourceImageRep =
    [sourceImage bestRepresentationForRect:targetFrame
                                   context:nil
                                     hints:nil];

    NSSize sourceSize = sourceImageRep.size;
    if (sourceSize.width <= 0 || sourceSize.height <= 0) {
        sourceSize = size;
    }
    CGFloat scale = MIN(size.width / sourceSize.width, size.height / sourceSize.height);
    NSSize drawingSize = NSMakeSize(sourceSize.width * scale, sourceSize.height * scale);
    NSRect drawingRect = NSMakeRect((size.width - drawingSize.width) / 2.0,
                                    (size.height - drawingSize.height) / 2.0,
                                    drawingSize.width,
                                    drawingSize.height);
    
    targetImage = [[NSImage alloc] initWithSize:size];
    
    NSAffineTransform *rotation = [NSAffineTransform transform];
    [rotation rotateByDegrees:180.0];
    NSAffineTransform *center = [NSAffineTransform transform];
    [center translateXBy:size.width / 2.0 yBy:size.height / 2.0];
    [rotation appendTransform:center];

    [targetImage lockFocus];
    [rotation concat];
    [[NSColor whiteColor] setFill];
    NSRectFill(targetFrame);
    [sourceImageRep drawInRect:drawingRect];
    [targetImage unlockFocus];
    
    return targetImage;
}

- (NSData *)deviceDataForImage:(NSImage *)image error:(NSError **)error
{
    if (!image || _dataSize <= 0) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileReadCorruptFileError
                                     userInfo:@{NSLocalizedDescriptionKey: @"The key image or its display buffer is invalid."}];
        }
        return nil;
    }

    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithData:image.TIFFRepresentation];
    if (!bitmap || !bitmap.bitmapData || bitmap.isPlanar) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileReadUnknownError
                                     userInfo:@{NSLocalizedDescriptionKey: @"Could not read the converted image bitmap."}];
        }
        return nil;
    }

    NSUInteger pixelCount = (NSUInteger)bitmap.pixelsWide * (NSUInteger)bitmap.pixelsHigh;
    NSUInteger samplesPerPixel = (NSUInteger)bitmap.samplesPerPixel;
    NSUInteger sourceLength = pixelCount * samplesPerPixel;
    if (pixelCount == 0 || samplesPerPixel < 3 || pixelCount > (NSUInteger)_dataSize / 3) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileReadCorruptFileError
                                     userInfo:@{NSLocalizedDescriptionKey: @"The converted bitmap dimensions are invalid for this key."}];
        }
        return nil;
    }

    NSMutableData *deviceData = [NSMutableData dataWithLength:(NSUInteger)_dataSize];
    const unsigned char *sourceBytes = bitmap.bitmapData;
    unsigned char *destinationBytes = deviceData.mutableBytes;
    NSUInteger destinationLength = 0;
    if (bitmap.hasAlpha) {
        if (samplesPerPixel != 4 || sourceLength % samplesPerPixel != 0) {
            if (error) {
                *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                             code:NSFileReadCorruptFileError
                                         userInfo:@{NSLocalizedDescriptionKey: @"The image bitmap has an unsupported alpha format."}];
            }
            return nil;
        }
        for (NSUInteger sourceIndex = 0; sourceIndex < sourceLength; sourceIndex++) {
            if (sourceIndex % samplesPerPixel == samplesPerPixel - 1) {
                continue;
            }
            if (destinationLength >= deviceData.length) {
                if (error) {
                    *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                                 code:NSFileWriteOutOfSpaceError
                                             userInfo:@{NSLocalizedDescriptionKey: @"The converted image is larger than the keyboard's image buffer."}];
                }
                return nil;
            }
            destinationBytes[destinationLength++] = sourceBytes[sourceIndex];
        }
    } else {
        destinationLength = MIN(sourceLength, deviceData.length);
        memcpy(destinationBytes, sourceBytes, destinationLength);
        if (sourceLength > deviceData.length) {
            if (error) {
                *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                             code:NSFileWriteOutOfSpaceError
                                         userInfo:@{NSLocalizedDescriptionKey: @"The converted image is larger than the keyboard's image buffer."}];
            }
            return nil;
        }
    }
    return deviceData;
}

@end
