//
//  OPMDeviceManager.m
//  OptimusPopularisManager
//

#import "OPMDeviceManager.h"

NSString * const OPMDeviceManagerErrorDomain = @"org.oltica.OptimusPopularisManager.Device";
NSString * const OPMDeviceWriteDidCompleteNotification = @"OPMDeviceWriteDidCompleteNotification";
NSString * const OPMDeviceWritePathKey = @"path";
NSString * const OPMDeviceWriteErrorKey = @"error";
NSString * const OPMDeviceWriteByteCountKey = @"byteCount";

static NSLock *OPMDiagnosticLogLock;

@implementation OPMDeviceManager

+ (void)initialize
{
    if (self == [OPMDeviceManager class]) {
        OPMDiagnosticLogLock = [[NSLock alloc] init];
    }
}

+ (NSURL *)deviceDirectoryURL
{
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSArray<NSURL *> *volumes = [fileManager mountedVolumeURLsIncludingResourceValuesForKeys:nil options:0];
    for (NSURL *volumeURL in volumes) {
        NSURL *deviceURL = [volumeURL URLByAppendingPathComponent:@"VOPTIMUS" isDirectory:YES];
        BOOL isDirectory = NO;
        if ([fileManager fileExistsAtPath:deviceURL.path isDirectory:&isDirectory] && isDirectory) {
            return deviceURL;
        }
    }
    return nil;
}

+ (NSURL *)diagnosticLogURL
{
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSURL *supportURL = [fileManager URLForDirectory:NSApplicationSupportDirectory
                                            inDomain:NSUserDomainMask
                                   appropriateForURL:nil
                                              create:YES
                                               error:nil];
    if (!supportURL) {
        NSLog(@"Could not locate Application Support for diagnostics.");
        return nil;
    }
    NSURL *appURL = [supportURL URLByAppendingPathComponent:@"OptimusPopularisManager" isDirectory:YES];
    NSError *error = nil;
    if (![fileManager createDirectoryAtURL:appURL
               withIntermediateDirectories:YES
                                attributes:nil
                                     error:&error]) {
        NSLog(@"Could not create diagnostics directory: %@", error);
        return nil;
    }
    return [appURL URLByAppendingPathComponent:@"Diagnostics.log"];
}

+ (NSData *)diagnosticLogData
{
    NSURL *logURL = [self diagnosticLogURL];
    if (!logURL) {
        return nil;
    }
    [OPMDiagnosticLogLock lock];
    NSData *data = [NSData dataWithContentsOfURL:logURL];
    [OPMDiagnosticLogLock unlock];
    return data;
}

+ (void)appendDiagnosticEvent:(NSString *)event details:(NSDictionary<NSString *,id> *)details
{
    NSURL *logURL = [self diagnosticLogURL];
    if (!logURL) {
        return;
    }

    NSMutableString *line = [NSMutableString stringWithFormat:@"%@ %@",
                             [[NSDate date] descriptionWithLocale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]],
                             event ?: @"event"];
    for (NSString *key in [[details allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
        id value = details[key];
        [line appendFormat:@" | %@=%@", key, value];
    }
    [line appendString:@"\n"];
    NSData *lineData = [line dataUsingEncoding:NSUTF8StringEncoding];

    [OPMDiagnosticLogLock lock];
    NSDictionary *logAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:logURL.path error:nil];
    if ([logAttributes[NSFileSize] unsignedLongLongValue] > 2 * 1024 * 1024) {
        NSFileHandle *truncateHandle = [NSFileHandle fileHandleForWritingAtPath:logURL.path];
        [truncateHandle truncateFileAtOffset:0];
        [truncateHandle closeFile];
    }
    NSFileHandle *handle = [NSFileHandle fileHandleForWritingAtPath:logURL.path];
    if (!handle) {
        [[NSFileManager defaultManager] createFileAtPath:logURL.path contents:nil attributes:nil];
        handle = [NSFileHandle fileHandleForWritingAtPath:logURL.path];
    }
    if (handle) {
        @try {
            [handle seekToEndOfFile];
            [handle writeData:lineData];
            [handle closeFile];
        } @catch (NSException *exception) {
            NSLog(@"Could not append diagnostics log: %@", exception);
        }
    }
    [OPMDiagnosticLogLock unlock];
}

+ (void)recordCurrentDeviceStatus
{
    NSURL *deviceURL = [self deviceDirectoryURL];
    if (!deviceURL) {
        [self appendDiagnosticEvent:@"device status" details:@{@"mounted": @NO}];
        return;
    }

    NSURL *volumeURL = [deviceURL URLByDeletingLastPathComponent];
    NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfFileSystemForPath:volumeURL.path error:nil];
    NSDictionary *appInfo = [[NSBundle mainBundle] infoDictionary];
    NSString *version = appInfo[@"CFBundleShortVersionString"] ?: @"unknown";
    NSString *build = appInfo[(NSString *)kCFBundleVersionKey] ?: @"unknown";
    [self appendDiagnosticEvent:@"device status"
                        details:@{@"mounted": @YES,
                                  @"volume": volumeURL.lastPathComponent ?: @"unknown",
                                  @"freeBytes": attributes[NSFileSystemFreeSize] ?: @"unknown",
                                  @"totalBytes": attributes[NSFileSystemSize] ?: @"unknown",
                                  @"macOS": [NSProcessInfo processInfo].operatingSystemVersionString,
                                  @"appVersion": version,
                                  @"appBuild": build}];
}

+ (BOOL)isAvailable
{
    return [self deviceDirectoryURL] != nil;
}

+ (NSData *)readDataAtRelativePath:(NSString *)relativePath error:(NSError **)error
{
    if (relativePath.length == 0 || relativePath.isAbsolutePath) {
        NSError *readError = [NSError errorWithDomain:NSCocoaErrorDomain
                                                 code:NSFileReadInvalidFileNameError
                                             userInfo:@{NSLocalizedDescriptionKey: @"A relative device path is required."}];
        if (error) *error = readError;
        return nil;
    }

    NSArray<NSString *> *components = [relativePath pathComponents];
    if ([components containsObject:@".."]) {
        NSError *readError = [NSError errorWithDomain:NSCocoaErrorDomain
                                                 code:NSFileReadInvalidFileNameError
                                             userInfo:@{NSLocalizedDescriptionKey: @"The device path cannot escape its VOPTIMUS directory."}];
        if (error) *error = readError;
        return nil;
    }

    NSURL *deviceURL = [self deviceDirectoryURL];
    if (!deviceURL) {
        NSError *readError = [NSError errorWithDomain:OPMDeviceManagerErrorDomain
                                                 code:OPMDeviceManagerErrorNotMounted
                                             userInfo:@{NSLocalizedDescriptionKey: @"Optimus Popularis storage is not mounted."}];
        if (error) *error = readError;
        [self appendDiagnosticEvent:@"device file read failed" details:@{@"path": relativePath,
                                                                          @"error": readError.localizedDescription}];
        return nil;
    }

    NSURL *fileURL = deviceURL;
    for (NSString *component in components) {
        fileURL = [fileURL URLByAppendingPathComponent:component];
    }

    NSError *readError = nil;
    NSData *data = [NSData dataWithContentsOfURL:fileURL options:0 error:&readError];
    NSMutableDictionary *details = [@{@"path": relativePath,
                                      @"result": data ? @"success" : @"failure"} mutableCopy];
    if (data) {
        details[@"bytes"] = @(data.length);
    } else {
        details[@"error"] = readError.localizedDescription ?: @"unknown error";
    }
    [self appendDiagnosticEvent:@"device file read" details:details];
    if (error) *error = readError;
    return data;
}

+ (BOOL)writeData:(NSData *)data toRelativePath:(NSString *)relativePath error:(NSError **)error
{
    if (!data || relativePath.length == 0 || relativePath.isAbsolutePath) {
        NSError *writeError = [NSError errorWithDomain:NSCocoaErrorDomain
                                                  code:NSFileWriteInvalidFileNameError
                                              userInfo:@{NSLocalizedDescriptionKey: @"A relative device path and data are required."}];
        if (error) *error = writeError;
        [self appendDiagnosticEvent:@"write rejected" details:@{@"path": relativePath ?: @"(nil)",
                                                                 @"error": writeError.localizedDescription}];
        [self postWriteResultForPath:relativePath error:writeError byteCount:data.length];
        return NO;
    }

    if ([relativePath isEqualToString:@"layout.sys"]) {
        NSError *writeError = [NSError errorWithDomain:NSCocoaErrorDomain
                                                  code:NSFileWriteNoPermissionError
                                              userInfo:@{NSLocalizedDescriptionKey: @"Refusing to overwrite the keyboard layout without verified layout data."}];
        if (error) *error = writeError;
        [self appendDiagnosticEvent:@"write rejected" details:@{@"path": relativePath,
                                                                 @"error": writeError.localizedDescription}];
        [self postWriteResultForPath:relativePath error:writeError byteCount:data.length];
        return NO;
    }

    NSURL *deviceURL = [self deviceDirectoryURL];
    if (!deviceURL) {
        NSError *writeError = [NSError errorWithDomain:OPMDeviceManagerErrorDomain
                                                  code:OPMDeviceManagerErrorNotMounted
                                              userInfo:@{NSLocalizedDescriptionKey: @"Optimus Popularis storage is not mounted."}];
        if (error) *error = writeError;
        [self appendDiagnosticEvent:@"write failed" details:@{@"path": relativePath,
                                                               @"bytes": @(data.length),
                                                               @"error": writeError.localizedDescription}];
        [self postWriteResultForPath:relativePath error:writeError byteCount:data.length];
        return NO;
    }

    NSArray<NSString *> *components = [relativePath pathComponents];
    if ([components containsObject:@".."]) {
        NSError *writeError = [NSError errorWithDomain:NSCocoaErrorDomain
                                                  code:NSFileWriteInvalidFileNameError
                                              userInfo:@{NSLocalizedDescriptionKey: @"The device path cannot escape its VOPTIMUS directory."}];
        if (error) *error = writeError;
        [self appendDiagnosticEvent:@"write rejected" details:@{@"path": relativePath,
                                                                 @"error": writeError.localizedDescription}];
        [self postWriteResultForPath:relativePath error:writeError byteCount:data.length];
        return NO;
    }

    NSURL *volumeURL = [deviceURL URLByDeletingLastPathComponent];
    NSDictionary *volumeAttributes = [[NSFileManager defaultManager] attributesOfFileSystemForPath:volumeURL.path error:nil];
    NSNumber *freeBytes = volumeAttributes[NSFileSystemFreeSize];
    NSNumber *totalBytes = volumeAttributes[NSFileSystemSize];
    NSURL *destinationURL = deviceURL;
    for (NSString *component in components) {
        destinationURL = [destinationURL URLByAppendingPathComponent:component];
    }

    NSDictionary *existingAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:destinationURL.path error:nil];
    BOOL isBrightnessCommand = [relativePath isEqualToString:@"order.sys"];
    NSMutableDictionary *details = [@{@"path": relativePath,
                                      @"bytes": @(data.length),
                                      @"volume": volumeURL.lastPathComponent ?: @"(unknown)",
                                      @"freeBytesBefore": freeBytes ?: @"unknown",
                                      @"totalBytes": totalBytes ?: @"unknown",
                                      @"existingBytes": existingAttributes[NSFileSize] ?: @"none",
                                      @"writeMode": isBrightnessCommand ? @"direct overwrite" : @"atomic replacement"} mutableCopy];
    if (isBrightnessCommand) {
        NSString *command = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        if (command) details[@"command"] = command;
    }

    NSError *writeError = nil;
    BOOL written = [data writeToURL:destinationURL
                            options:isBrightnessCommand ? 0 : NSDataWritingAtomic
                              error:&writeError];
    if (error) {
        *error = writeError;
    }
    if (written) {
        details[@"result"] = @"success";
    } else {
        details[@"result"] = @"failure";
        details[@"errorDomain"] = writeError.domain ?: @"unknown";
        details[@"errorCode"] = @(writeError.code);
        details[@"error"] = writeError.localizedDescription ?: @"unknown error";
    }
    [self appendDiagnosticEvent:@"device file write" details:details];
    [self postWriteResultForPath:relativePath error:writeError byteCount:data.length];
    return written;
}

+ (void)postWriteResultForPath:(NSString *)relativePath error:(NSError *)error byteCount:(NSUInteger)byteCount
{
    NSMutableDictionary *userInfo = [@{OPMDeviceWritePathKey: relativePath ?: @"(unknown)",
                                       OPMDeviceWriteByteCountKey: @(byteCount)} mutableCopy];
    if (error) userInfo[OPMDeviceWriteErrorKey] = error;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:OPMDeviceWriteDidCompleteNotification
                                                            object:self
                                                          userInfo:userInfo];
    });
}

@end
