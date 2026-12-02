//
//  FaceFullSDK.h
//  facefullsdk.framework
//
//  Identixia FaceFullSDK for iOS (LX engine line).
//  Public API matches Face-LX-Android-SDK FaceFullSDK.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreMedia/CoreMedia.h>

FOUNDATION_EXPORT double facefullsdkVersionNumber;
FOUNDATION_EXPORT const unsigned char facefullsdkVersionString[];

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(int, FaceFullSDKError) {
    FaceFullSDKOK = 0,
    FaceFullSDKErrLicense = 1,
    FaceFullSDKErrExpired = 2,
    FaceFullSDKErrNotActivated = 3,
    FaceFullSDKErrInit = 4,
    FaceFullSDKErrBadArgs = 5,
    FaceFullSDKErrEngine = 6,
};

typedef NS_ENUM(int, FaceFullSDKLivenessMode) {
    FaceFullSDKLivenessModeFast = 0,
    FaceFullSDKLivenessModeAccuracy = 1,
};

__attribute__((visibility("default")))
@interface FaceFullDetectConfig : NSObject
@property (nonatomic, assign) BOOL wantLiveness;
@property (nonatomic, assign) FaceFullSDKLivenessMode livenessMode;
@property (nonatomic, assign) BOOL wantQuality;
@property (nonatomic, assign) BOOL wantPose;
@property (nonatomic, assign) BOOL wantAgeGender;
@property (nonatomic, assign) BOOL wantExpression;
@property (nonatomic, assign) BOOL wantLandmarks;
@end

__attribute__((visibility("default")))
@interface FaceFullHit : NSObject
@property (nonatomic, readonly) CGRect bounds;
@property (nonatomic, readonly) float score;
@property (nonatomic, readonly) float liveness;
@property (nonatomic, readonly) float quality;
@property (nonatomic, readonly) float yaw;
@property (nonatomic, readonly) float pitch;
@property (nonatomic, readonly) float roll;
@property (nonatomic, readonly) int age;
@property (nonatomic, readonly) int gender;
@property (nonatomic, readonly, copy) NSString *genderLabel;
@property (nonatomic, readonly) float eyesOpen;
@property (nonatomic, readonly) float smile;
@property (nonatomic, readonly) float mouthOpen;
@property (nonatomic, readonly, copy) NSArray<NSNumber *> *landmarks;
@end

__attribute__((visibility("default")))
@interface FaceFullLivenessResult : NSObject
@property (nonatomic, readonly) float score;
@property (nonatomic, readonly) float quality;
@property (nonatomic, readonly) FaceFullSDKLivenessMode mode;
@property (nonatomic, readonly) BOOL ok;
@end

__attribute__((visibility("default")))
@interface FaceFullMatchResult : NSObject
@property (nonatomic, readonly) float score;
@property (nonatomic, readonly, strong, nullable) FaceFullHit *faceA;
@property (nonatomic, readonly, strong, nullable) FaceFullHit *faceB;
@end

__attribute__((visibility("default")))
@interface FaceFullTrackHit : NSObject
@property (nonatomic, readonly) int64_t trackId;
@property (nonatomic, readonly, strong) FaceFullHit *face;
@end

__attribute__((visibility("default")))
@interface FaceFullIdScore : NSObject
@property (nonatomic, readonly) int64_t trackId;
@property (nonatomic, readonly) float score;
@end

@class FaceFullFrame;
@class FaceFullTracker;
@class FaceFullCameraSession;

__attribute__((visibility("default")))
@interface FaceFullSDK : NSObject

+ (int)OK;
+ (int)ERR_LICENSE;
+ (int)ERR_EXPIRED;
+ (int)ERR_NOT_ACTIVATED;
+ (int)ERR_INIT;
+ (int)ERR_BAD_ARGS;
+ (int)ERR_ENGINE;

+ (float)MATCH_THRESHOLD;
+ (float)LIVENESS_THRESHOLD;
+ (int)TEMPLATE_SIZE;

+ (NSString *)getMachineCode;
+ (int)activate:(NSString *)license;
+ (int)initSDK;
+ (void)releaseSDK;
+ (BOOL)isActivated;
+ (BOOL)allowsRecognition;
+ (BOOL)allowsLiveness;
+ (NSString *)getLicenseStatus;
+ (NSString *)lastError;
+ (int)setThreadCount:(int)n;
+ (int)getThreadCount;

+ (NSArray<FaceFullHit *> *)detectFrame:(FaceFullFrame *)frame config:(nullable FaceFullDetectConfig *)config;
+ (NSArray<FaceFullHit *> *)detectImage:(UIImage *)image config:(nullable FaceFullDetectConfig *)config;
+ (NSArray<NSNumber *> *)landmarksForFrame:(FaceFullFrame *)frame face:(FaceFullHit *)face;

+ (FaceFullLivenessResult *)checkLivenessFrame:(FaceFullFrame *)frame
                                          face:(FaceFullHit *)face
                                          mode:(FaceFullSDKLivenessMode)mode;
+ (FaceFullLivenessResult *)checkLivenessImage:(UIImage *)image
                                          mode:(FaceFullSDKLivenessMode)mode;

+ (nullable NSData *)extractTemplateFromFrame:(FaceFullFrame *)frame face:(FaceFullHit *)face;
+ (nullable NSData *)extractTemplateFromImage:(UIImage *)image;
+ (float)compareTemplates:(NSData *)a with:(NSData *)b;
+ (FaceFullMatchResult *)matchFacesImageA:(UIImage *)a imageB:(UIImage *)b;

+ (nullable FaceFullCameraSession *)openIpCamera:(NSString *)url
                                           user:(nullable NSString *)user
                                       password:(nullable NSString *)password;

@end

/** One decoded frame. detect and template share it. Close when finished. */
__attribute__((visibility("default")))
@interface FaceFullFrame : NSObject
+ (nullable instancetype)fromUIImage:(UIImage *)image;
+ (nullable instancetype)fromSampleBuffer:(CMSampleBufferRef)sampleBuffer;
+ (nullable instancetype)fromFile:(NSString *)path;
+ (nullable instancetype)fromJpeg:(NSData *)bytes;
+ (nullable instancetype)fromPng:(NSData *)bytes;
- (int)width;
- (int)height;
- (nullable FaceFullFrame *)rotate90:(int)quarters;
- (void)mirrorVertical:(BOOL)vertical;
- (nullable FaceFullFrame *)crop:(CGRect)rect;
- (nullable NSData *)toJpeg:(int)quality;
- (void)close;
@end

__attribute__((visibility("default")))
@interface FaceFullTracker : NSObject
+ (nullable instancetype)create;
- (int)setParam:(NSString *)key value:(NSString *)value;
- (NSArray<FaceFullTrackHit *> *)feed:(FaceFullFrame *)frame;
- (void)lock:(int64_t)trackId;
- (void)unlock:(int64_t)trackId;
- (void)purge:(int64_t)trackId;
- (void)setName:(int64_t)trackId name:(NSString *)name;
- (NSString *)getName:(int64_t)trackId;
- (nullable NSData *)templateFor:(int64_t)trackId;
- (NSArray<FaceFullIdScore *> *)match:(NSData *)templateData maxCount:(int)maxCount;
- (NSArray<FaceFullIdScore *> *)match:(NSData *)templateData maxCount:(int)maxCount threshold:(float)threshold;
- (nullable NSData *)save;
- (int)loadData:(NSData *)data;
- (int)loadPath:(NSString *)path;
- (void)close;
@end

__attribute__((visibility("default")))
@interface FaceFullCameraSession : NSObject
- (nullable FaceFullFrame *)grab;
- (void)close;
@end

NS_ASSUME_NONNULL_END
