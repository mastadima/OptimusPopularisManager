//
//  OPMDeviceManager.h
//  OptimusPopularisManager
//

#import <Foundation/Foundation.h>

FOUNDATION_EXPORT NSString * const OPMDeviceManagerErrorDomain;
FOUNDATION_EXPORT NSString * const OPMDeviceWriteDidCompleteNotification;
FOUNDATION_EXPORT NSString * const OPMDeviceWritePathKey;
FOUNDATION_EXPORT NSString * const OPMDeviceWriteErrorKey;
FOUNDATION_EXPORT NSString * const OPMDeviceWriteByteCountKey;

typedef NS_ENUM(NSInteger, OPMDeviceManagerErrorCode) {
    OPMDeviceManagerErrorNotMounted = 1
};

@interface OPMDeviceManager : NSObject

+ (NSURL *)deviceDirectoryURL;
+ (BOOL)isAvailable;
+ (NSURL *)diagnosticLogURL;
+ (NSData *)diagnosticLogData;
+ (void)appendDiagnosticEvent:(NSString *)event details:(NSDictionary<NSString *, id> *)details;
+ (void)recordCurrentDeviceStatus;
+ (NSData *)readDataAtRelativePath:(NSString *)relativePath error:(NSError **)error;
+ (BOOL)writeData:(NSData *)data toRelativePath:(NSString *)relativePath error:(NSError **)error;

@end
